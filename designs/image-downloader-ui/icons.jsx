/* ============================================================
   icons.jsx — the prototype's icon surface.

   Icons resolve to the HMSymbol glyph font through HMSYMBOL (name → codepoint
   from the official HarmonyOS Symbol dictionary,
   ../harmonyos-mobile/assets/hmsymbol-map.json). Names without a published
   symbol keep the 24px line paths below — the same fallback the app uses.

   The map mirrors SYMBOL_RES in entry/src/main/ets/view/Icons.ets; when an icon
   moves, move both.
   ============================================================ */

/** Glyph name → HarmonyOS Symbol codepoint (PUA; drawn with the HMSymbol font). */
const HMSYMBOL = {
  list: 0xF0069,
  settings: 0xF0020,
  search: 0xF0029,
  refresh: 0xF00C7,
  check: 0xF0013,
  close: 0xF0056,
  download: 0xF089D,
  image: 0xF0003,
  livephoto: 0xF05F7,
  layers: 0xF04A2,
  archive: 0xF00DF,
  sliders: 0xF0072,
  trash: 0xF0001,
  share: 0xF003D,
  export: 0xF0420,
  pencil: 0xF0073,
  chevronRight: 0xF00D9,
  grid: 0xF00E3,
  chevronDown: 0xF00DB,
  chevronUp: 0xF00D8,
  play: 0xF00B4,
  pause: 0xF086B,
  retry: 0xF00C8,
  plus: 0xF0035,
  folder: 0xF00C5,
  sun: 0xF0050,
  moon: 0xF002D,
  clock: 0xF03DD,
  alert: 0xF0109,
  checkCircle: 0xF000F,
  circle: 0xF0007,
  xCircle: 0xF0055,
  scan: 0xF0123,
  inbox: 0xF089D,
  sparkle: 0xF0037,
  eye: 0xF0120,
  copy: 0xF04A2,
  paste: 0xF019D,
  arrowRight: 0xF0231,
  crop: 0xF0161,
  brush: 0xF07DE,
  rectangle: 0xF0070,
  rotateLeft: 0xF0364,
  undo: 0xF01F3,
  palette: 0xF0125,
};

const ICONS = {
  compass: (<><circle cx="12" cy="12" r="9" /><path d="M16 8 14 14 8 16 10 10Z" /></>),
  list: (<><path d="M9 6h11 M9 12h11 M9 18h11" /><circle cx="4" cy="6" r="0.7" /><circle cx="4" cy="12" r="0.7" /><circle cx="4" cy="18" r="0.7" /></>),
  settings: (<><path d="M10 2h4l0.7 2.8 2.5 1.4 2.7 -0.8 2 3.4 -2 2.1v2.2l2 2.1 -2 3.4 -2.7 -0.8 -2.5 1.4L14 22h-4l-0.7 -2.8 -2.5 -1.4 -2.7 0.8 -2 -3.4 2 -2.1v-2.2l-2 -2.1 2 -3.4 2.7 0.8 2.5 -1.4Z" /><circle cx="12" cy="12" r="3.5" /></>),
  search: (<><circle cx="11" cy="11" r="7" /><path d="M16.6 16.6 21 21" /></>),
  globe: (<path d="M22 12C22 17.5228 17.5228 22 12 22C6.47715 22 2 17.5228 2 12C2 6.47715 6.47715 2 12 2C17.5228 2 22 6.47715 22 12ZM2 12H22M12 2C14.6667 5 16 8.5 16 12C16 15.5 14.6667 19 12 22C9.33333 19 8 15.5 8 12C8 8.5 9.33333 5 12 2Z" />),
  wifi: (<><path d="M9.3333 15.0186C10.0667 14.3626 11.0161 14 12 14C12.9839 14 13.9333 14.3626 14.6667 15.0186M6.6667 12.0372C8.1334 10.7253 10.0322 10 12 10C13.9678 10 15.8666 10.7253 17.3333 12.0372M4 9.0557C6.2001 7.0879 9.0483 6 12 6C14.9517 6 17.7999 7.0879 20 9.0557" /><circle cx="12" cy="18" r="0.01" /></>),
  refresh: (<><path d="M20.5 12a8.5 8.5 0 1 1-2.6-6.1" /><path d="M20.5 4.6V10H15" /></>),
  check: (<path d="M5 12.6 10 17.5 19 6.8" />),
  close: (<><path d="M6 6 18 18" /><path d="M18 6 6 18" /></>),
  download: (<><path d="M12 3.5v11" /><path d="M7.4 10.2 12 14.8l4.6-4.6" /><path d="M4.5 19.8h15" /></>),
  image: (<><rect x="3" y="4.5" width="18" height="15" rx="3" /><circle cx="8.6" cy="9.6" r="1.5" /><path d="M4.5 18l4.8-4.6 3 2.9 3.4-3.4 3.8 3.6" /></>),
  layers: (<><path d="M12 3.5 3.5 8l8.5 4.5L20.5 8z" /><path d="M3.5 12.6 12 17.1l8.5-4.5" /><path d="M3.5 16.9 12 21.4l8.5-4.5" /></>),
  archive: (<><rect x="3" y="4" width="18" height="4.6" rx="1.8" /><path d="M4.8 8.6v9.2a2 2 0 0 0 2 2h10.4a2 2 0 0 0 2-2V8.6" /><path d="M10 12.6h4" /></>),
  sliders: (<><path d="M4 7.5h8.4" /><path d="M18.4 7.5H20" /><circle cx="15.4" cy="7.5" r="2.2" /><path d="M4 16.5h3.4" /><path d="M13.4 16.5H20" /><circle cx="10.4" cy="16.5" r="2.2" /></>),
  trash: (<><path d="M4.5 7h15" /><path d="M9.5 7V5.4a1.4 1.4 0 0 1 1.4-1.4h2.2a1.4 1.4 0 0 1 1.4 1.4V7" /><path d="M6.6 7l.9 11.6a2 2 0 0 0 2 1.9h5a2 2 0 0 0 2-1.9L17.4 7" /><path d="M10.4 11v5.6" /><path d="M13.6 11v5.6" /></>),
  share: (<><circle cx="17.8" cy="5.6" r="2.6" /><circle cx="6.2" cy="12" r="2.6" /><circle cx="17.8" cy="18.4" r="2.6" /><path d="M8.5 10.7 15.5 7" /><path d="M8.5 13.3 15.5 17" /></>),
  export: (<><path d="M12 15.5V4" /><path d="M7.8 8.2 12 4l4.2 4.2" /><path d="M4.5 15.4v2.8a2 2 0 0 0 2 2h11a2 2 0 0 0 2-2v-2.8" /></>),
  pencil: (<><path d="M4 20h4.2L19.4 8.8a2.6 2.6 0 0 0-3.7-3.7L4.5 16.3 4 20z" /><path d="M14.6 6.2l3.7 3.7" /></>),
  chevronRight: (<path d="M9.5 5.5 16 12l-6.5 6.5" />),
  grid: (<><rect x="4" y="4" width="7" height="7" rx="1.8" /><rect x="13" y="4" width="7" height="7" rx="1.8" /><rect x="4" y="13" width="7" height="7" rx="1.8" /><rect x="13" y="13" width="7" height="7" rx="1.8" /></>),
  chevronDown: (<path d="M5.5 9.5 12 16l6.5-6.5" />),
  chevronUp: (<path d="M5.5 14.5 12 8l6.5 6.5" />),
  play: (<path d="M8.2 5.6v12.8L18.6 12z" />),
  pause: (<><path d="M9.4 5.5v13" /><path d="M14.6 5.5v13" /></>),
  retry: (<><path d="M3.5 12a8.5 8.5 0 1 0 2.6-6.1" /><path d="M3.5 4.6V10H9" /></>),
  plus: (<><path d="M12 5.4v13.2" /><path d="M5.4 12h13.2" /></>),
  folder: (<path d="M3 7.2a2 2 0 0 1 2-2h3.5l2.1 2.2H19a2 2 0 0 1 2 2v8.4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z" />),
  sun: (<><circle cx="12" cy="12" r="4.2" /><path d="M12 2.6v2.2" /><path d="M12 19.2v2.2" /><path d="M4.4 4.4 6 6" /><path d="M18 18l1.6 1.6" /><path d="M2.6 12h2.2" /><path d="M19.2 12h2.2" /><path d="M4.4 19.6 6 18" /><path d="M18 6l1.6-1.6" /></>),
  moon: (<path d="M20.2 14.6A8.6 8.6 0 1 1 9.4 3.8a7 7 0 0 0 10.8 10.8z" />),
  clock: (<><circle cx="12" cy="12" r="8.4" /><path d="M12 7.4V12l3.4 2" /></>),
  alert: (<><circle cx="12" cy="12" r="8.6" /><path d="M12 7.8v4.8" /><path d="M12 16.1h.01" /></>),
  checkCircle: (<><circle cx="12" cy="12" r="8.6" /><path d="M8.2 12.3 11 15.1l5-5.2" /></>),
  xCircle: (<><circle cx="12" cy="12" r="8.6" /><path d="M9.4 9.4 14.6 14.6" /><path d="M14.6 9.4 9.4 14.6" /></>),
  scan: (<><path d="M4 9V6.5A2.5 2.5 0 0 1 6.5 4H9" /><path d="M15 4h2.5A2.5 2.5 0 0 1 20 6.5V9" /><path d="M20 15v2.5a2.5 2.5 0 0 1-2.5 2.5H15" /><path d="M9 20H6.5A2.5 2.5 0 0 1 4 17.5V15" /><path d="M4 12h16" /></>),
  window: (<><rect x="3" y="4.5" width="18" height="15" rx="2.6" /><path d="M3 9h18" /><path d="M6.4 6.8h.01" /><path d="M9.2 6.8h.01" /></>),
  inbox: (<><path d="M3.6 13.6 6 5.6a2 2 0 0 1 1.9-1.4h8.2A2 2 0 0 1 18 5.6l2.4 8" /><path d="M3.6 13.6H8l1.2 2.4h5.6l1.2-2.4h4.4v4.4a2 2 0 0 1-2 2H5.6a2 2 0 0 1-2-2z" /></>),
  sparkle: (<><path d="M12 3.4l1.7 4.9 4.9 1.7-4.9 1.7L12 16.6l-1.7-4.9L5.4 10l4.9-1.7z" /><path d="M18.4 16.4l.7 2 2 .7-2 .7-.7 2-.7-2-2-.7 2-.7z" /></>),
  copy: (<><rect x="9" y="9" width="11.4" height="11.4" rx="2.4" /><path d="M5.6 15.4H4.6a1.6 1.6 0 0 1-1.6-1.6V5.6A1.6 1.6 0 0 1 4.6 4h8.2a1.6 1.6 0 0 1 1.6 1.6v1" /></>),
  grip: (<path d="M5 4C5 4.5523 4.5523 5 4 5C3.4477 5 3 4.5523 3 4C3 3.4477 3.4477 3 4 3C4.5523 3 5 3.4477 5 4ZM13 4C13 4.5523 12.5523 5 12 5C11.4477 5 11 4.5523 11 4C11 3.4477 11.4477 3 12 3C12.5523 3 13 3.4477 13 4ZM21 4C21 4.5523 20.5523 5 20 5C19.4477 5 19 4.5523 19 4C19 3.4477 19.4477 3 20 3C20.5523 3 21 3.4477 21 4ZM5 12C5 12.5523 4.5523 13 4 13C3.4477 13 3 12.5523 3 12C3 11.4477 3.4477 11 4 11C4.5523 11 5 11.4477 5 12ZM13 12C13 12.5523 12.5523 13 12 13C11.4477 13 11 12.5523 11 12C11 11.4477 11.4477 11 12 11C12.5523 11 13 11.4477 13 12ZM21 12C21 12.5523 20.5523 13 20 13C19.4477 13 19 12.5523 19 12C19 11.4477 19.4477 11 20 11C20.5523 11 21 11.4477 21 12ZM5 20C5 20.5523 4.5523 21 4 21C3.4477 21 3 20.5523 3 20C3 19.4477 3.4477 19 4 19C4.5523 19 5 19.4477 5 20ZM13 20C13 20.5523 12.5523 21 12 21C11.4477 21 11 20.5523 11 20C11 19.4477 11.4477 19 12 19C12.5523 19 13 19.4477 13 20ZM21 20C21 20.5523 20.5523 21 20 21C19.4477 21 19 20.5523 19 20C19 19.4477 19.4477 19 20 19C20.5523 19 21 19.4477 21 20Z" />),
  shield: (<path d="M5.1825 5.168C7.8303 4.854 9.8295 3.532 11.0242 2.373C11.537 1.876 12.463 1.876 12.9758 2.373C14.1705 3.532 16.1697 4.854 18.8175 5.168C19.4672 5.246 20 5.751 20 6.383V12.571C20 14.345 19.7111 16.151 18.612 17.573C17.4097 19.128 15.5033 20.87 12.8298 21.852C12.2945 22.049 11.7055 22.049 11.1702 21.852C8.4967 20.87 6.5903 19.128 5.388 17.573C4.2889 16.151 4 14.345 4 12.571V6.383C4 5.751 4.5328 5.246 5.1825 5.168Z" />),
  eye: (<><path d="M2.9 12S6.5 5.9 12 5.9 21.1 12 21.1 12 17.5 18.1 12 18.1 2.9 12 2.9 12z" /><circle cx="12" cy="12" r="3" /></>),
  dot: (<circle cx="12" cy="12" r="3" />),
};

function Icon(props) {
  const { name, size = 24, stroke = 1.7, className, style } = props;
  const codepoint = HMSYMBOL[name];
  if (codepoint !== undefined) {
    // HMSymbol carries emphasis in its weight; the app maps the same 1.7 / 2.0 /
    // 2.6 unit strokes onto Regular / Medium / Bold.
    const weight = stroke >= 2.4 ? 700 : (stroke >= 1.9 ? 500 : 400);
    return (
      <span
        className={className ? 'hm-symbol ' + className : 'hm-symbol'}
        style={Object.assign({ fontSize: size + 'px', fontWeight: weight }, style)}
        aria-hidden="true"
      >
        {String.fromCodePoint(codepoint)}
      </span>
    );
  }
  return (
    <svg
      className={className}
      style={style}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={stroke}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      focusable="false"
    >
      {ICONS[name] || ICONS.dot}
    </svg>
  );
}

Object.assign(window, { Icon, ICONS });
