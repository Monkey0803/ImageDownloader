/**
 * 网格重排时的滚动锚点：只做 key ↔ index 的纯计算，宿主与单测共用。
 *
 * 折展会跨断点改变列数，`updateFlowRows()` 之后原来那一项的下标会变；记住 key 再找回
 * 新下标，比记住旧 offset 稳定得多。
 */
export class ScrollAnchor {
  static keyAt(keys: string[], index: number): string {
    if (index < 0 || index >= keys.length) { return ''; }
    return keys[index];
  }

  static indexOf(keys: string[], key: string): number {
    if (key.length === 0) { return -1; }
    return keys.indexOf(key);
  }
}
