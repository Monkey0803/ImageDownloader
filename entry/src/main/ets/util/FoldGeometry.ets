/**
 * 折痕几何：只做纯计算，不碰 ArkUI，方便宿主单测直接跑。
 *
 * 输入是已经换算成 vp、并映射到页面坐标的折痕矩形与窗口尺寸；输出是方向、
 * 钳位后的折痕带和上下两个内容区边界。坐标映射、监听与生命周期都在 `service/FoldState`。
 */
export class FoldRect {
  left: number = 0;
  top: number = 0;
  width: number = 0;
  height: number = 0;
}

export class FoldRegion {
  /** 是否拿到了真实折痕；false 时调用方按 50% 中线回退。 */
  known: boolean = false;
  /** 竖折痕（折痕带是一条竖着的窄条）。 */
  vertical: boolean = false;
  horizontal: boolean = false;
  left: number = 0;
  top: number = 0;
  width: number = 0;
  height: number = 0;
}

export class FoldSplit {
  /** 上半区内容底边界（已扣掉 16vp 安全间距）。 */
  upperBottom: number = 0;
  /** 下半区内容顶边界（已加上 40vp 安全间距）。 */
  lowerTop: number = 0;
}

export class FoldGeometry {
  /** 轴比阈值：超过它才敢只凭宽高判方向。 */
  static readonly AXIS_RATIO: number = 1.35;
  /** 折痕厚度不超过对应维度的 35%，超过就按薄边估算。 */
  static readonly MAX_THICKNESS_RATIO: number = 0.35;
  /** 异常折痕的薄边估算值（vp）。 */
  static readonly THIN_THICKNESS: number = 8;
  /** 上分区内容与折痕的安全间距。 */
  static readonly UPPER_GAP: number = 16;
  /** 下分区内容与折痕的安全间距。 */
  static readonly LOWER_GAP: number = 40;

  /**
   * 折痕方向：true = 竖折痕（高明显大于宽）。
   *
   * 三级判断：轴比阈值优先 → 视口覆盖率兜底 → 最后按高宽谁更大。
   * 不能只比较 width/height：接近正方形的折痕数据在折叠过程中会抖动。
   */
  static vertical(width: number, height: number, viewportWidth: number = 0): boolean {
    const w: number = Math.abs(width);
    const h: number = Math.abs(height);
    if (w <= 0 && h <= 0) { return false; }
    if (h >= w * FoldGeometry.AXIS_RATIO) { return true; }
    if (w >= h * FoldGeometry.AXIS_RATIO) { return false; }
    if (viewportWidth > 0) { return w < viewportWidth * 0.6; }
    return h >= w;
  }

  /** 折痕厚度钳位：超过对应维度 35% 时退回薄边估算，避免把半屏当折痕。 */
  static clampThickness(thickness: number, dimension: number): number {
    const value: number = Math.abs(thickness);
    if (dimension <= 0) { return 0; }
    if (value > dimension * FoldGeometry.MAX_THICKNESS_RATIO) {
      return Math.min(value, FoldGeometry.THIN_THICKNESS);
    }
    return value;
  }

  /** 把原始折痕矩形规整成带方向与钳位的结果；宽高任一为 0 视为没有折痕数据。 */
  static region(rect: FoldRect, viewportWidth: number, viewportHeight: number): FoldRegion {
    const region: FoldRegion = new FoldRegion();
    const width: number = Math.abs(rect.width);
    const height: number = Math.abs(rect.height);
    if (width <= 0 || height <= 0) { return region; }
    const vertical: boolean = FoldGeometry.vertical(width, height, viewportWidth);
    const thickness: number = FoldGeometry.clampThickness(vertical ? width : height,
      vertical ? viewportWidth : viewportHeight);
    region.known = true;
    region.vertical = vertical;
    region.horizontal = !vertical;
    region.left = rect.left;
    region.top = rect.top;
    region.width = vertical ? thickness : width;
    region.height = vertical ? height : thickness;
    return region;
  }

  /**
   * 上下分区边界。
   *
   * 有横折痕时锚定真实边界，再各留 16 / 40vp 内容间距；没有折痕数据时按 50% 中线回退，
   * 保证悬停态仍然有可用的上下分区。竖折痕不做上下拆分（upperBottom = 视口高）。
   */
  static split(region: FoldRegion, viewportHeight: number): FoldSplit {
    const split: FoldSplit = new FoldSplit();
    const height: number = Math.max(0, viewportHeight);
    if (region.known && region.horizontal) {
      split.upperBottom = Math.max(0, region.top - FoldGeometry.UPPER_GAP);
      split.lowerTop = Math.min(height, region.top + region.height + FoldGeometry.LOWER_GAP);
      if (split.lowerTop < split.upperBottom) { split.lowerTop = split.upperBottom; }
      return split;
    }
    if (region.known && region.vertical) {
      split.upperBottom = height;
      split.lowerTop = 0;
      return split;
    }
    split.upperBottom = Math.max(0, height * 0.5 - FoldGeometry.UPPER_GAP);
    split.lowerTop = Math.min(height, height * 0.5 + FoldGeometry.LOWER_GAP);
    return split;
  }
}
