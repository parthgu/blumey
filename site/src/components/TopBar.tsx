import { DownloadButton } from "./DownloadButton";
import { CloseIcon, GithubIcon, WavesIcon } from "./icons";

const GITHUB = "https://github.com/parthgu/blumey";

/** On a phone the links fold into a menu that drops down from the bar. */
export function TopBar() {
  return (
    <nav className="top-bar">
      <a className="home" href="#top">blumey</a>
      <a className="wide" href="#price">price</a>
      <a className="wide" href="#questions">questions</a>
      <a className="wide icon" href={GITHUB} aria-label="GitHub" title="github"><GithubIcon /></a>
      <DownloadButton isShort />
      <button className="menu-button" popoverTarget="menu" aria-label="Menu"><WavesIcon /><CloseIcon /></button>
      <div id="menu" className="menu" popover="auto" onClick={(event) => event.currentTarget.hidePopover()}>
        <a href="#turn">your turn</a>
        <a href="#price">price</a>
        <a href="#questions">questions</a>
        <a href={GITHUB}>github <GithubIcon /></a>
      </div>
    </nav>
  );
}
