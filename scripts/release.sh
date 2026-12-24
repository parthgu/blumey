#!/bin/sh
# Makes build/release/blumey.dmg, the file people download.
#
#   ./scripts/release.sh 1.0           signed, and checked by Apple
#   ./scripts/release.sh --test 1.0    all but Apple's part, which needs no
#                                      account. Other Macs will refuse it.
#
# It publishes nothing: it ends by saying how to. docs/development.md has the setup.
set -eu
cd "$(dirname "$0")/.."

fail() { echo "$*" >&2; exit 1; }

testing=false
if [ "${1:-}" = --test ]; then testing=true; shift; fi
version="${1:-}"
case "$version" in *[!0-9.]*) version= ;; esac
echo "$version" | grep -Eqx '[0-9]+\.[0-9]+(\.[0-9]+)?' || fail "Usage: $0 [--test] VERSION, such as 1.0"

profile=blumey # Where notarytool keeps the sign-in, in the keychain.
out=build/release # Not build/, where the copy in daily use may be running.
app="$out/Blumey.app"
dmg="$out/blumey.dmg"

# ---- Everything that could stop it, before the slow part ----

sign_as=-
if ! $testing; then
    [ -z "$(git status --porcelain)" ] || fail "There are changes that aren't committed."
    git fetch --quiet origin main
    [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || fail "This isn't the main branch as it is on GitHub."
    [ -z "$(git ls-remote --tags origin "v$version")" ] || fail "Version $version is already out."

    found="$(security find-identity -v -p codesigning | grep '"Developer ID Application: ' || true)"
    sign_as="${BLUMEY_SIGN_AS:-$(echo "$found" | awk '{ print $2 }')}"
    [ -n "$sign_as" ] || fail "No Developer ID Application certificate on this Mac. See Release in docs/development.md."
    [ "$(echo "$sign_as" | wc -l)" -eq 1 ] || fail "More than one certificate. Set BLUMEY_SIGN_AS to the code of one:
$found"
    xcrun notarytool history --keychain-profile "$profile" >/dev/null 2>&1 ||
        fail "Can't sign in to Apple's notary service. See Release in docs/development.md."
fi

rm -rf "$out"
mkdir -p "$out"

echo "Testing"
swift test >"$out/test.log" 2>&1 || { cat "$out/test.log" >&2; fail "The tests don't pass."; }

# ---- The app ----

echo "Building"
BLUMEY_OUT="$out" BLUMEY_VERSION="$version" BLUMEY_BUILD="$(git rev-list --count HEAD)" BLUMEY_SIGN_AS="$sign_as" \
    ./scripts/build-app.sh >"$out/build.log" 2>&1 || { cat "$out/build.log" >&2; fail "It doesn't build."; }
codesign --verify --deep --strict "$app"
if grep -rqF "$HOME" "$app"; then fail "The app has the name of a folder on this Mac in it."; fi

# ---- The disk image: the app, and somewhere to drag it ----

echo "Packing"
mkdir "$out/disk"
# Moved, not copied: macOS would take a second Blumey lying around for the real one.
mv "$app" "$out/disk/"
ln -s /Applications "$out/disk/Applications"
hdiutil create -quiet -volname Blumey -srcfolder "$out/disk" -fs HFS+ -format UDZO "$dmg"
rm -rf "$out/disk"

if ! $testing; then
    codesign --sign "$sign_as" --timestamp --identifier app.blumey.Blumey.disk "$dmg"

    # Apple checks everything inside, and its answer covers the app as well.
    echo "Waiting for Apple, usually less than 15 minutes"
    answer="$(xcrun notarytool submit "$dmg" --keychain-profile "$profile" --wait --output-format json)" || true
    detail() { echo "$answer" | plutil -extract "$1" raw -o - - 2>/dev/null || true; }
    if [ "$(detail status)" != Accepted ]; then
        echo "$answer" >&2
        [ -z "$(detail id)" ] || xcrun notarytool log "$(detail id)" --keychain-profile "$profile" >&2 || true
        [ -n "$(detail status)" ] || fail "No answer from Apple."
        fail "Apple didn't accept it."
    fi
    xcrun stapler staple -q "$dmg"
fi

# ---- What someone else's Mac will find ----

echo "Checking"
disk="$(mktemp -d)"
trap 'hdiutil detach -quiet "$disk" || true; rmdir "$disk"' EXIT
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$disk" "$dmg"
codesign --verify --deep --strict "$disk/Blumey.app"
if $testing; then
    echo "Made $dmg, for trying out on this Mac only."
    exit
fi
xcrun stapler validate -q "$dmg"
spctl --assess --type open --context context:primary-signature "$dmg"
spctl --assess --type execute "$disk/Blumey.app"

cat <<END
Made $dmg, ready for everybody.
SHA-256: $(shasum -a 256 "$dmg" | cut -d ' ' -f 1)

Try it first. Then, to put it on GitHub for all to see:

  gh release create v$version $dmg --target $(git rev-parse HEAD) --title "blumey $version" --generate-notes
END
