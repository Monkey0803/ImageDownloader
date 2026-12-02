/** 可提供稳定行 key 的数据源；不依赖 ArkUI。 */
export interface ScrollAnchorSource {
  totalCount(): number;
  getKey(index: number): string;
}

/** 发现与图库共用的重排恢复流程；调度可注入，便于验证连续重排和取消。 */
export class ScrollAnchorRestorer {
  private timer: number = -1;
  private generation: number = 0;
  private pendingKey: string = '';
  private schedule: (action: () => void) => number;
  private unschedule: (id: number) => void;

  constructor(
    schedule: (action: () => void) => number = (action: () => void): number => setTimeout(action, 0),
    unschedule: (id: number) => void = (id: number): void => clearTimeout(id)
  ) {
    this.schedule = schedule;
    this.unschedule = unschedule;
  }

  restoring(): boolean { return this.pendingKey.length > 0; }

  capture(source: ScrollAnchorSource, first: number): string {
    // 上一轮恢复尚未完成时，继续锚定原 key，不能捕获重排中的临时下标。
    if (this.restoring()) { return this.pendingKey; }
    return first >= 0 && first < source.totalCount() ? source.getKey(first) : '';
  }

  restore(source: ScrollAnchorSource, key: string, scroll: (index: number) => void): void {
    this.cancel();
    if (key.length === 0) { return; }
    this.pendingKey = key;
    const generation: number = this.generation;
    this.timer = this.schedule((): void => {
      if (generation !== this.generation) { return; }
      this.timer = -1;
      try {
        // 延迟执行时重新找 key，兼容期间发生的筛选、增删与第二次重排。
        for (let index: number = 0; index < source.totalCount(); index++) {
          if (source.getKey(index) === key) { scroll(index); break; }
        }
      } finally {
        if (generation === this.generation) { this.pendingKey = ''; }
      }
    });
  }

  cancel(): void {
    this.generation++;
    if (this.timer >= 0) { this.unschedule(this.timer); }
    this.timer = -1;
    this.pendingKey = '';
  }
}
