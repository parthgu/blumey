<p align="center">
  <a href="https://blumey.app"><img src="docs/images/icon.png" width="128" alt=""></a>
</p>

<h1 align="center">blumey</h1>

<p align="center">a moving wallpaper for your mac, grown from a word</p>

<p align="center">
  <a href="https://blumey.app/download"><img src="docs/images/button.png" width="243" alt="download for mac"></a>
  <br>
  <sub>free and open source. macos 14 or later, m1 or newer</sub>
</p>

<br>

<p align="center">
  <img src="docs/images/blumey.webp" width="880" alt="a macbook with the blumey panel open. each time a new word is typed, the wallpaper fades to new colours and keeps flowing.">
</p>

<br>

## type a word

it becomes a slowly flowing gradient. the same word always gives the same colours, on every mac. click one to see it move.

<p align="center">
  <a href="https://blumey.app/?seed=ada"><img src="docs/images/ada.webp" width="32%" alt="ada"></a>
  <a href="https://blumey.app/?seed=ocean"><img src="docs/images/ocean.webp" width="32%" alt="ocean"></a>
  <a href="https://blumey.app/?seed=borrow"><img src="docs/images/borrow.webp" width="32%" alt="borrow"></a>
  <a href="https://blumey.app/?seed=hello"><img src="docs/images/hello.webp" width="32%" alt="hello"></a>
  <a href="https://blumey.app/?seed=mint"><img src="docs/images/mint.webp" width="32%" alt="mint"></a>
  <a href="https://blumey.app/?seed=sunday"><img src="docs/images/sunday.webp" width="32%" alt="sunday"></a>
</p>

can't think of a word? leave it on daily, and you get a new one every day.

## questions

<details>
<summary>how do i install it?</summary>
<br>

open the download, drag blumey to applications, and open it. then click its icon in the menu bar.

</details>

<details>
<summary>where is the icon?</summary>
<br>

if the menu bar is full, macos hides icons behind the notch. open blumey again and the panel appears in the top right corner.

</details>

<details>
<summary>will it slow my mac down?</summary>
<br>

it stops drawing whenever you can't see it: behind your windows, when the screen is locked, and in low power mode. it also rests on battery, unless you turn that off in settings.

</details>

<details>
<summary>how do i get my old wallpaper back?</summary>
<br>

quit blumey.

</details>

<details>
<summary>is there a screensaver?</summary>
<br>

yes, with the same picture as your wallpaper. install it from settings in the panel, then choose it in system settings: wallpaper, screen saver…, other, show all, blumey. macos only starts it if your display stays on for longer than the screensaver's delay.

</details>

<details>
<summary>does it move on the lock screen?</summary>
<br>

no, macos has no public way to do that. "show on lock screen" in settings keeps a still picture there that changes with your word. turn it off and your old one comes back.

</details>

<details>
<summary>can i share one?</summary>
<br>

yes. "copy link" in the panel gives you a link like <a href="https://blumey.app/?seed=ada">blumey.app/?seed=ada</a>.

</details>

## build it yourself

you need macos 14 or later and a recent xcode.

```sh
git clone https://github.com/parthgu/blumey.git
cd blumey
./scripts/build-app.sh
open build/Blumey.app
```

tests, releases and a map of the code are in [docs/development.md](docs/development.md).

## thanks

the colours come from [graditar](https://graditar.dev). blumey is under the [mit license](LICENSE).
