import { Control, Font, Layout, Space } from '../theme/UiValues';

/** Pure responsive geometry shared by pages, navigation and overlays. */
export class ResponsiveLayout {
  static scaledLine(line: string, fontScale: number): number {
    return Number.parseFloat(line) * Math.max(1, fontScale);
  }

  /** Add only the part of an inset that the component's layout has not already avoided. */
  static remainingSafeInset(inset: number, avoided: number): number {
    return Math.max(0, inset - Math.max(0, avoided));
  }

  /** Convert a window-relative fold boundary into an actual content viewport. */
  static contentBoundary(boundary: number, origin: number, length: number): number {
    return Math.max(0, Math.min(length, boundary - origin));
  }

  static buttonHeight(small: boolean, fontScale: number): number {
    return Math.max(small ? Control.buttonSmall : Control.button,
      ResponsiveLayout.scaledLine(small ? Font.buttonSmallLine : Font.buttonLine, fontScale)
        + (small ? Space.s4 : Space.s6) * 2);
  }

  static segmentItemHeight(tight: boolean, fontScale: number): number {
    return Math.max(tight ? Control.segmentItem : Control.button,
      ResponsiveLayout.scaledLine(tight ? Font.captionLine : Font.segmentLine, fontScale) + Space.s8);
  }

  static titleHeight(tall: boolean, fontScale: number): number {
    return Math.max(tall ? Layout.tbLayerSecondary : Layout.tbLayerNormal,
      ResponsiveLayout.scaledLine(Font.titleLine, fontScale) + Space.s16
        + (tall ? Space.s2 + ResponsiveLayout.scaledLine(Font.subtitleLine, fontScale) : 0));
  }

  static fieldHeight(fontScale: number): number {
    return Math.max(Control.field, ResponsiveLayout.scaledLine(Font.bodyLine, fontScale) + Space.s16);
  }

  static searchHeight(fontScale: number): number {
    return Math.max(Control.search, ResponsiveLayout.scaledLine(Font.bodyLine, fontScale) + Space.s8);
  }

  static settingSelectHeight(fontScale: number): number {
    return Math.max(Control.settingSelect, ResponsiveLayout.scaledLine(Font.bodyLine, fontScale) + Space.s8);
  }

  static navHeight(fontScale: number): number {
    return Math.ceil(Math.max(Layout.tabBarHeight, Control.icon + Space.s2
      + ResponsiveLayout.scaledLine(Font.captionLine, fontScale) + Space.s8) / Space.s4) * Space.s4;
  }

  /** Preserve useful text width before placing a thumbnail/control beside it. */
  static stackedDetails(width: number, fontScale: number): boolean {
    return width > 0 && width / Math.max(1, fontScale) < 300;
  }

  static segmentWidth(labels: string[], fontSize: number, itemPadding: number, fontScale: number): number {
    if (labels.length === 0) { return 0; }
    let widest: number = 0;
    for (const label of labels) {
      let advance: number = 0;
      for (let i: number = 0; i < label.length; i += 1) {
        advance += label.charCodeAt(i) > 0x2e80 ? fontSize : fontSize * 0.6;
      }
      widest = Math.max(widest, advance * Math.max(1, fontScale) + itemPadding * 2);
    }
    return Space.s2 * 2 + (widest + Space.s2) * labels.length + Space.s2 * (labels.length - 1);
  }

  static pagePadding(width: number): number {
    if (width >= 840) { return Layout.pagePadWide; }
    if (width >= 600) { return Layout.pagePadMedium; }
    return Layout.pagePad;
  }

  static overlayWidth(width: number, left: number, right: number, maximum: number): number {
    return Math.max(0, Math.min(maximum, width - left - right - Space.s12 * 2));
  }

  static tabSideMargin(width: number, left: number, right: number, fontScale: number = 1): number {
    const inset: number = Math.max(ResponsiveLayout.pagePadding(width), left, right);
    // 四个双字页签；大字号至少保留每项文字宽度与左右各8vp，沿用原高度/字号。
    const desired: number = Math.max(Layout.tabBarWidth, (Font.tab * 2 * Math.max(1, fontScale) + Space.s8 * 2) * 4);
    return Math.max(inset, (width - desired) / 2);
  }

  static tabBarWidth(width: number, left: number, right: number, fontScale: number = 1): number {
    return Math.max(0, width - ResponsiveLayout.tabSideMargin(width, left, right, fontScale) * 2);
  }

  static sheetHeight(height: number, top: number, bottom: number, keyboard: number): number {
    return Math.max(0, (height - top - Math.max(bottom, keyboard)) * 0.9);
  }

  static centeredSheet(width: number): boolean {
    return width >= Control.sheetBreakpoint;
  }

  static discoverColumns(width: number): number {
    if (width > 0 && width < 360) { return 2; }
    if (width >= 720) { return 4; }
    return 3;
  }

  /** 批量来源卡片的图片列数；宽度是卡片所在内容区的实际可用宽度。 */
  static batchColumns(width: number): number {
    if (width > 0 && width < 330) { return 3; }
    if (width >= 740) { return 6; }
    if (width >= 540) { return 5; }
    return 4;
  }

  static libraryColumns(width: number, square: boolean): number {
    if (width > 0 && width < 360) { return square ? 2 : 1; }
    if (width >= 840) { return square ? 6 : 4; }
    if (width >= 600) { return square ? 4 : 3; }
    return square ? 3 : 2;
  }
}
