import { BatchPageGroup, BatchPageGroups, BatchPageResult } from './BatchPageGroups';

/**
 * 批量网页解析的并行上限。
 *
 * ArkWeb 的全尺寸 Web 在模拟器高负载下会长时间占用主线程并触发冻屏；当前固定 1 路，
 * 队列仍保留有界并行能力，真机稳定性验证通过后再考虑提升。
 */
export const BATCH_PAGE_CONCURRENCY: number = 1;

/** Bounded browser ownership, with a generation boundary around every asynchronous result. */
export class BatchPageQueue {
  private generation: number = 0;

  cancel(): void { this.generation++; }

  /** 串行入口，保留给单组重试和既有调用方。 */
  async run(groups: BatchPageGroup[], resolve: (group: BatchPageGroup) => Promise<BatchPageResult>,
    changed: () => void): Promise<void> {
    await this.runParallel(groups,
      (group: BatchPageGroup, _slot: number): Promise<BatchPageResult> => resolve(group), changed, 1);
  }

  /** 有界并行：最多 concurrency 个 group 同时解析，每个 worker 固定占用一个 resolver 槽位。 */
  async runParallel(groups: BatchPageGroup[],
    resolve: (group: BatchPageGroup, slot: number) => Promise<BatchPageResult>,
    changed: () => void, concurrency: number): Promise<void> {
    if (groups.length === 0) { return; }
    const generation: number = ++this.generation;
    const slots: number = Math.max(1, Math.min(concurrency, groups.length));
    let next: number = 0;
    const worker = async (slot: number): Promise<void> => {
      while (true) {
        if (generation !== this.generation) { return; }
        const index: number = next;
        next++;
        if (index >= groups.length) { return; }
        const group: BatchPageGroup = groups[index];
        if (group.status === 'ready') { continue; }
        group.status = 'loading'; group.message = ''; changed();
        try {
          const result: BatchPageResult = await resolve(group, slot);
          if (generation !== this.generation) { return; }
          BatchPageGroups.accept(group, result);
        } catch (error) {
          if (generation !== this.generation) { return; }
          group.status = 'failed';
          group.message = error instanceof Error ? error.message : '网页解析失败，请重试';
        }
        changed();
      }
    };
    const workers: Promise<void>[] = [];
    for (let slot: number = 0; slot < slots; slot++) { workers.push(worker(slot)); }
    await Promise.all(workers);
  }
}
