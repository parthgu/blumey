const line = { fill: "none", stroke: "currentColor", strokeWidth: 2, strokeLinecap: "round", strokeLinejoin: "round" } as const;

export const ShuffleIcon = () => (
  <svg width="20" height="20" viewBox="0 0 20 20" aria-hidden {...line}>
    <path d="M2 5.5h2.6c1.2 0 2.3.6 3 1.6l3.8 5.8c.7 1 1.8 1.6 3 1.6H18M2 14.5h2.6c1.2 0 2.3-.6 3-1.6l.5-.7M11 7.6l.4-.5c.7-1 1.8-1.6 3-1.6H18M15.5 3 18 5.5 15.5 8M15.5 12l2.5 2.5-2.5 2.5" />
  </svg>
);

export const CheckIcon = () => (
  <svg width="16" height="16" viewBox="0 0 16 16" aria-hidden>
    <circle cx="8" cy="8" r="8" />
    <path d="m4.6 8.3 2.3 2.3 4.5-4.9" fill="none" stroke="#fff" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
  </svg>
);

export const AppleIcon = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" aria-hidden fill="currentColor">
    <path d="M12.152 6.896c-.948 0-2.415-1.078-3.96-1.04-2.04.027-3.91 1.183-4.961 3.014-2.117 3.675-.546 9.103 1.519 12.09 1.013 1.454 2.208 3.09 3.792 3.039 1.52-.065 2.09-.987 3.935-.987 1.831 0 2.35.987 3.96.948 1.637-.026 2.676-1.48 3.676-2.948 1.156-1.688 1.636-3.325 1.662-3.415-.039-.013-3.182-1.221-3.22-4.857-.026-3.04 2.48-4.494 2.597-4.559-1.429-2.09-3.623-2.324-4.39-2.376-2-.156-3.675 1.09-4.61 1.09zM15.53 3.83c.843-1.012 1.4-2.427 1.245-3.83-1.207.052-2.662.805-3.532 1.818-.78.896-1.454 2.338-1.273 3.714 1.338.104 2.715-.688 3.559-1.701" />
  </svg>
);

export const GithubIcon = () => (
  <svg width="20" height="20" viewBox="0 0 16 16" aria-hidden fill="currentColor">
    <path d="M8 0c4.42 0 8 3.58 8 8a8.013 8.013 0 0 1-5.45 7.59c-.4.08-.55-.17-.55-.38 0-.27.01-1.13.01-2.2 0-.75-.25-1.23-.54-1.48 1.78-.2 3.65-.88 3.65-3.95 0-.88-.31-1.59-.82-2.15.08-.2.36-1.02-.08-2.12 0 0-.67-.22-2.2.82-.64-.18-1.32-.27-2-.27-.68 0-1.36.09-2 .27-1.53-1.03-2.2-.82-2.2-.82-.44 1.1-.16 1.92-.08 2.12-.51.56-.82 1.28-.82 2.15 0 3.06 1.86 3.75 3.64 3.95-.23.2-.44.55-.51 1.07-.46.21-1.61.55-2.33-.66-.15-.24-.6-.83-1.23-.82-.67.01-.27.38.01.53.34.19.73.9.82 1.13.16.45.68 1.31 2.69.94 0 .67.01 1.3.01 1.49 0 .21-.15.45-.55.38A7.995 7.995 0 0 1 0 8c0-4.42 3.58-8 8-8Z" />
  </svg>
);

/** The menu button: the usual three lines, but wavy. */
export const WavesIcon = () => (
  <svg width="20" height="20" viewBox="0 0 20 20" aria-hidden {...line}>
    <path d="M2 4.5c2.7-2 5.3-2 8 0s5.3 2 8 0M2 10c2.7-2 5.3-2 8 0s5.3 2 8 0M2 15.5c2.7-2 5.3-2 8 0s5.3 2 8 0" />
  </svg>
);

export const CloseIcon = () => (
  <svg width="20" height="20" viewBox="0 0 20 20" aria-hidden {...line}>
    <path d="m4 4 12 12M16 4 4 16" />
  </svg>
);

/** Blumey in a menu bar: the app icon without its colours. The app draws the same shape. */
export const BlumeyIcon = () => (
  <svg width="18" height="18" viewBox="0 0 18 18" aria-hidden fill="currentColor">
    <path opacity="0.35" d="M5 1h8a4 4 0 0 1 4 4v8a4 4 0 0 1-4 4H5a4 4 0 0 1-4-4V5a4 4 0 0 1 4-4zm4 2a6 6 0 1 0 0 12A6 6 0 0 0 9 3z" />
    <path d="M3.6 6.38C5.7 6.36 7.8 5.52 9.78 5.1S12 4.56 13.02 4.55A6 6 0 0 0 3.6 6.38zM13.98 5.65C12.6 7.5 10.8 8.52 9 9.9S6.18 12.6 6.24 14.33A6 6 0 0 0 13.98 5.65z" />
    <path opacity="0.7" d="M3.15 7.67C4.5 7.2 6 7.08 6.9 7.2C7.56 7.32 6.9 8.1 6.18 9S4.68 10.8 3.74 11.88A6 6 0 0 1 3.15 7.67z" />
  </svg>
);
