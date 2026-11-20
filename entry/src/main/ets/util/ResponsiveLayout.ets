/** Pure responsive breakpoints derived from the space each image tile needs. */
export class ResponsiveLayout {
  static discoverColumns(width: number): number {
    if (width > 0 && width < 360) { return 2; }
    if (width >= 720) { return 4; }
    return 3;
  }

  static libraryColumns(width: number, square: boolean): number {
    if (width > 0 && width < 360) { return square ? 2 : 1; }
    if (width >= 840) { return square ? 6 : 4; }
    if (width >= 600) { return square ? 4 : 3; }
    return square ? 3 : 2;
  }
}
