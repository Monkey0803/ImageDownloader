/* App resources own the palette and dimensions. AGENTS.md defines the UI contract. */

/** Theme-aware colours. Each name mirrors a CSS custom property. */
export class Palette {
  static readonly previewCanvas: Resource = $r('app.color.preview_canvas');
  static readonly primaryButton: Resource = $r('app.color.primary_button');
  static readonly previewSecondary: Resource = $r('app.color.preview_secondary');
  static readonly previewSurface: Resource = $r('app.color.preview_surface');
  static readonly previewFadeSolid: Resource = $r('app.color.preview_fade_solid');
  static readonly previewFadeSoft: Resource = $r('app.color.preview_fade_soft');
  static readonly progressStripe: Resource = $r('app.color.progress_stripe');
  static readonly brand: Resource = $r('app.color.brand');
  /** Selected tab foreground; the dark variant stays readable on translucent glass. */
  static readonly tabSelected: Resource = $r('app.color.tab_selected');
  static readonly brandSoft: Resource = $r('app.color.brand_soft');
  static readonly brandFaint: Resource = $r('app.color.brand_faint');
  static readonly confirm: Resource = $r('app.color.confirm');
  static readonly alert: Resource = $r('app.color.alert');
  static readonly warning: Resource = $r('app.color.warning');

  static readonly fontPrimary: Resource = $r('app.color.font_primary');
  static readonly fontSecondary: Resource = $r('app.color.font_secondary');
  static readonly fontTertiary: Resource = $r('app.color.font_tertiary');
  static readonly fontFourth: Resource = $r('app.color.font_fourth');
  static readonly fontOnPrimary: Resource = $r('app.color.font_on_primary');

  static readonly bg: Resource = $r('app.color.bg');
  static readonly bgCanvas: Resource = $r('app.color.bg_canvas');
  static readonly card: Resource = $r('app.color.card');
  static readonly sheetTint: Resource = $r('app.color.sheet_tint');
  static readonly cardSunken: Resource = $r('app.color.card_sunken');
  static readonly divider: Resource = $r('app.color.divider');
  static readonly switchOff: Resource = $r('app.color.switch_off');
  static readonly hover: Resource = $r('app.color.hover');
  static readonly pressed: Resource = $r('app.color.pressed');
  static readonly scrim: Resource = $r('app.color.scrim');
  static readonly glass: Resource = $r('app.color.glass');
  static readonly glassStrong: Resource = $r('app.color.glass_strong');
  /** 标题栏常显玻璃背板；系统材质不可用时的降级表面。 */
  static readonly titleGlass: Resource = $r('app.color.title_glass');

  static readonly chipOkBg: Resource = $r('app.color.chip_ok_bg');
  static readonly chipWarnBg: Resource = $r('app.color.chip_warn_bg');
  static readonly chipAlertBg: Resource = $r('app.color.chip_alert_bg');
  static readonly dangerBg: Resource = $r('app.color.danger_bg');
  static readonly dangerBgPress: Resource = $r('app.color.danger_bg_press');
  static readonly viewerBg: Resource = $r('app.color.viewer_bg');
  /** 防窥遮罩的底色，见 .privacy-veil。 */
  static readonly privacyVeil: Resource = $r('app.color.privacy_veil');
  static readonly segOn: Resource = $r('app.color.seg_on');
  /** Theme-specific selected menu background, paired with the semantic foreground. */
  static readonly selectOnBg: Resource = $r('app.color.select_on_bg');
  static readonly sheen: Resource = $r('app.color.sheen');

  static readonly shadowCard: Resource = $r('app.color.shadow_card');
  static readonly shadowFloat: Resource = $r('app.color.shadow_float');
  static readonly shadowAction: Resource = $r('app.color.shadow_action');

  static readonly fadeSolid: Resource = $r('app.color.fade_solid');
  static readonly fadeStrong: Resource = $r('app.color.fade_strong');
  static readonly fadeSoft: Resource = $r('app.color.fade_soft');
  static readonly fadeNone: Resource = $r('app.color.fade_none');

  static readonly transparent: ResourceColor = Color.Transparent;
  static readonly white: ResourceColor = Color.White;
}

// Resource-owned values, generated for numeric layout and font-scale-aware line heights.
export { Space, Radius, Layout, Font, Control, Motion } from './UiValues';

/** Shared shadow recipes matching `--shadow-*`. */
export class Shadow {
  static card(): ShadowOptions {
    return Shadow.none();
  }

  static float(): ShadowOptions {
    return { radius: 32, color: $r('app.color.shadow_float'), offsetX: 0, offsetY: 8 };
  }

  static action(): ShadowOptions {
    return { radius: 48, color: $r('app.color.shadow_action'), offsetX: 0, offsetY: 8 };
  }

  static none(): ShadowOptions {
    return { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 };
  }
}

/** 0..100, guarding against a zero total. */
export function percentOf(processed: number, total: number): number {
  if (total <= 0) {
    return 0;
  }
  return Math.max(0, Math.min(100, Math.round((processed / total) * 100)));
}

/** "—" / "512 B" / "1.3 MB" / "2.10 GB", matching the prototype's formatBytes. */
export function formatBytes(bytes: number): string {
  if (bytes <= 0) {
    return '—';
  }
  if (bytes < 1024) {
    return bytes.toString() + ' B';
  }
  if (bytes < 1024 * 1024) {
    return (bytes / 1024).toFixed(0) + ' KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return (bytes / 1024 / 1024).toFixed(1) + ' MB';
  }
  return (bytes / 1024 / 1024 / 1024).toFixed(2) + ' GB';
}

/** "刚刚" / "今天 14:28" / "10-09 09:24", matching the prototype's timestamps. */
export function formatMoment(at: number, now: number): string {
  if (at <= 0) {
    return '—';
  }
  const elapsed: number = now - at;
  if (elapsed < 60 * 1000) {
    return '刚刚';
  }
  const stamp: Date = new Date(at);
  const today: Date = new Date(now);
  const pad = (value: number): string => value < 10 ? '0' + value.toString() : value.toString();
  const clock: string = pad(stamp.getHours()) + ':' + pad(stamp.getMinutes());
  const sameDay: boolean = stamp.getFullYear() === today.getFullYear()
    && stamp.getMonth() === today.getMonth()
    && stamp.getDate() === today.getDate();
  if (sameDay) {
    return '今天 ' + clock;
  }
  const yesterday: Date = new Date(now - 24 * 60 * 60 * 1000);
  const wasYesterday: boolean = stamp.getFullYear() === yesterday.getFullYear()
    && stamp.getMonth() === yesterday.getMonth()
    && stamp.getDate() === yesterday.getDate();
  if (wasYesterday) {
    return '昨天 ' + clock;
  }
  return pad(stamp.getMonth() + 1) + '-' + pad(stamp.getDate()) + ' ' + clock;
}

/** Upper-case extension badge ("JPG", "WEBP"), or "IMG" when there is none. */
export function kindOf(name: string): string {
  const dot: number = name.lastIndexOf('.');
  if (dot <= 0 || dot === name.length - 1) {
    return 'IMG';
  }
  return name.substring(dot + 1).toUpperCase();
}

/** Host portion of a URL, for the compact browser chrome. */
export function hostOf(url: string): string {
  const withoutScheme: string = url.replace(new RegExp('^[a-zA-Z]+://'), '');
  const slash: number = withoutScheme.indexOf('/');
  return slash > 0 ? withoutScheme.substring(0, slash) : withoutScheme;
}
