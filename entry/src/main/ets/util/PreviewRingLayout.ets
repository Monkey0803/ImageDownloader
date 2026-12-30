/** Position and velocity are measured in photos and photos per second. */
export interface RingPose {
  x: number;
  y: number;
  width: number;
  height: number;
  yaw: number;
  depth: number;
}

export class PreviewRingLayout {
  // Odd window keeps equally many neighbours on both sides; recycle at the back.
  static readonly capacity: number = 19;

  static wrap(value: number, count: number): number {
    return count > 0 ? ((value % count) + count) % count : 0;
  }

  static distance(index: number, position: number, count: number): number {
    return PreviewRingLayout.wrap(index - position + count / 2, count) - count / 2;
  }

  static visible(center: number, count: number): number[] {
    const size: number = Math.min(count, PreviewRingLayout.capacity);
    const result: number[] = [];
    for (let i = 0; i < size; i++) {
      result.push(PreviewRingLayout.wrap(center + i - Math.floor(size / 2), count));
    }
    return result;
  }

  // Project a decelerating fling over the standard transition; bound travel to half the render window.
  static destination(position: number, velocity: number, seconds: number): number {
    const limit: number = Math.floor(PreviewRingLayout.capacity / 2);
    return Math.round(position + Math.min(limit, Math.max(-limit, velocity * seconds / 2)));
  }

  static pose(distance: number, count: number, w: number, h: number, aspect: number,
    expansion: number): RingPose {
    const size: number = Math.min(PreviewRingLayout.capacity, count);
    const d: number = Math.abs(distance);
    // Leave a wider arc for the enlarged foreground card. Small albums use equal angular spacing.
    const step: number = 2 * Math.PI / size;
    const first: number = Math.max(step, Math.PI / 3);
    const angle: number = Math.sign(distance) * (d <= 1 ? first * d :
      first + (Math.PI - first) * (d - 1) / Math.max(1, size / 2 - 1));
    const depth: number = (1 + Math.cos(angle)) / 2;
    const proximity: number = Math.max(0, 1 - d);
    const blend: number = expansion * proximity * proximity * (3 - 2 * proximity);
    const span: number = Math.min(w, h * 1.85);
    const small: number = span * (size <= 5 ? 0.32 : 0.24) * (0.8 + 0.2 * depth);
    const ratio: number = aspect > 0 ? aspect : 1.5;
    const full: number = Math.min(span * 0.6, h * 0.64 * ratio);
    // Reserve room above a portrait for the back row, without moving the orbit as slides change.
    const rise: number = Math.min(h * 0.16, span * 0.23);
    return {
      x: Math.sin(angle) * span * (size === 2 ? 0.31 : (size <= 5 ? 0.34 : 0.38)),
      y: rise * (2 * depth - 1) - (1 - depth) * Math.min(h * 0.12, span * 0.14),
      width: small + (full - small) * blend,
      height: small / 1.5 + (full / ratio - small / 1.5) * blend,
      yaw: -Math.sin(angle / 2) * 72,
      depth: depth
    };
  }
}
