import { BatchItem, DownloadItem, failureKindOf } from '../model/Models';
import { TAB_SETTINGS } from '../model/Navigation';
import { batchViewOf, BatchView } from '../model/BatchView';
import { DownloadStore } from '../service/DownloadStore';
import { fileUri } from '@kit.CoreFileKit';
import { UiPort } from '../service/UiPort';
import { ScreenMetrics } from '../theme/Metrics';
import { CollectionGroups, CollectionSummary } from '../service/CollectionGroups';
import { TaskRow, TaskRows } from './TaskRows';
import { formatBytes } from '../theme/Tokens';
import { FloatDownload, FLOAT_DOWNLOAD_STATE } from '../service/FloatDownload';

/** 任务状态筛选的取值与显示顺序；与 `TasksViewModel.statusFilter` 一一对应。 */
export const TASK_STATUS_IDS: string[] = ['all', 'active', 'completed', 'failed', 'cancelled'];
export const TASK_STATUS_LABELS: string[] = ['全部', '进行中', '已完成', '失败', '已取消'];

/**
 * 「任务」页的 ViewModel：下载队列 + 打包批次。
 *
 * 原先把「进行中 / 已结束 / 打包任务 / 徽标数」这几个派生列表写在 Index 的方法里，
 * 而 build 会**反复调用**它们 —— 一次渲染里 `activeTasks()` 被调 2 次、`settledTasks()` 3 次、
 * `batchViews()` 2 次，每次都是对 `downloads` 的一次全量扫描。列表一长就是几百次无谓比较。
 *
 * 派生状态只在 `sync()` 时算一次并写入 @Trace 字段，build 只读结果。任务状态从
 * 「进行中」转到「已结束」时，ForEach 需要观察到新数组，才能插入对应卡片。
 */
@ObservedV2
export class TasksViewModel {
  private ui: UiPort = new UiPort();
  private scroller: Scroller = new Scroller();
  readonly rows: TaskRows = new TaskRows();
  /**
   * 已完成任务的封面路径缓存：key 里带状态与路径，任务一变 key 就变。
   * 渲染路径上不再对同一张卡反复同步 `fs.accessSync`。
   */
  private thumbCache: Map<string, string> = new Map();

  private cachedCoverPath(task: DownloadItem): string {
    if (task.status !== 'completed') { return ''; }
    const key: string = task.id + '|' + task.status + '|' + task.path + '|' + task.stillPath
      + '|' + task.animated;
    const cached: string | undefined = this.thumbCache.get(key);
    if (cached !== undefined) { return cached; }
    const path: string = task.kind === 'livephoto' ? task.stillPath : task.path;
    const value: string = path.length > 0 && DownloadStore.exists(path) ? path : '';
    if (this.thumbCache.size > 256) { this.thumbCache.clear(); }
    this.thumbCache.set(key, value);
    return value;
  }

  thumbnailSource(task: DownloadItem): string {
    if (task.status !== 'completed') { return task.url; }
    const path: string = this.cachedCoverPath(task);
    return path.length > 0 ? fileUri.getUriFromPath(path) : '';
  }

  firstFramePath(task: DownloadItem): string {
    return task.animated && task.kind !== 'livephoto' ? this.cachedCoverPath(task) : '';
  }

  isActiveStatus(status: string): boolean {
    return status === 'running' || status === 'starting' || status === 'queued'
      || status === 'waiting' || status === 'paused';
  }

  isSettledStatus(status: string): boolean {
    return status === 'completed' || status === 'failed' || status === 'cancelled';
  }

  toggleSearch(): void {
    this.searching = !this.searching;
    if (!this.searching) { this.query = ''; }
    this.sync();
  }

  endSearch(): void {
    if (!this.searching && this.query.length === 0) { return; }
    this.searching = false;
    this.query = '';
    this.sync();
  }

  setQuery(value: string): void {
    this.query = value;
    this.sync();
  }

  private settledTitle(): string {
    if (this.statusFilter === 'completed') { return '已完成'; }
    if (this.statusFilter === 'failed') { return '失败'; }
    if (this.statusFilter === 'cancelled') { return '已取消'; }
    return '已结束';
  }

  private rebuildCollectionOptions(): void {
    const names: string[] = [];
    for (const group of this.collections) { names.push(group.name); }
    const key: string = names.join('\u0001');
    // 名称没变就不要换数组身份：标题栏里的 Select 会因为新 @Param 重建，
    // 任务状态刷新时这会连带重排整个 HDS 标题槽。
    if (key !== this.collectionOptionsKey) {
      const options: SelectOption[] = [{ value: '全部来源' }];
      for (let index: number = 0; index < names.length; index += 1) {
        options.push({ value: names[index] });
      }
      this.collectionOptions = options;
      this.collectionOptionsKey = key;
    }
    const nextIndex: number = this.collectionFilter === '*' ? 0
      : this.collections.findIndex((group: CollectionSummary): boolean =>
        group.id === this.collectionFilter) + 1;
    if (this.selectedCollectionIndex !== nextIndex) { this.selectedCollectionIndex = nextIndex; }
    const selected: CollectionSummary | undefined = this.selectedCollection();
    const nextName: string = selected === undefined ? '全部来源' : selected.name;
    if (this.selectedCollectionName !== nextName) { this.selectedCollectionName = nextName; }
  }

  private computeSettledMixed(settled: DownloadItem[]): boolean {
    if (settled.length < 2) { return false; }
    const first: string = settled[0].status;
    for (let index: number = 1; index < settled.length; index += 1) {
      if (settled[index].status !== first) { return true; }
    }
    return false;
  }

  /** `DownloadStore` 的两张表在这里的镜像。 */
  @Trace downloads: DownloadItem[] = [];
  @Trace batches: BatchItem[] = [];
  @Trace concurrency: number = 3;
  @Trace scrolled: boolean = false;

  @Trace active: DownloadItem[] = [];
  @Trace settled: DownloadItem[] = [];
  @Trace batchViews: BatchView[] = [];
  @Trace collectionFilter: string = '*';
  @Trace collections: CollectionSummary[] = [];
  @Trace statusFilter: string = 'all';
  @Trace statusCounts: number[] = [0, 0, 0, 0, 0];
  /** 来源下拉的选项与当前下标，避免 build 里反复分配数组 / findIndex。 */
  @Trace collectionOptions: SelectOption[] = [{ value: '全部来源' }];
  @Trace selectedCollectionIndex: number = 0;
  /** 选项名称未变时不要重建数组，否则标题栏里的 Select 会随每次 sync 重新布局。 */
  private collectionOptionsKey: string = '';
  /** 标题行是否需要显示来源下拉；只在来源数量 / 当前筛选真正变化时更新。 */
  @Trace showSources: boolean = false;
  /** 当前来源显示名；标题栏直接读它，避免通过 collections 在本轮 build 里反复查找。 */
  @Trace selectedCollectionName: string = '全部来源';
  /** 是否至少有一条单图任务或打包批次；只在有无记录变化时更新。 */
  @Trace hasRecords: boolean = false;
  /** 已结束区块里是否混有多种状态；同质时不显示每行的状态胶囊。 */
  @Trace settledMixed: boolean = false;
  /** 队列摘要在空闲时是重复信息，只在确有活动 / 失败时显示。 */
  @Trace summaryVisible: boolean = false;
  @Trace searching: boolean = false;
  @Trace query: string = '';
  /** 包含批次成员和批次本身，供页签徽标使用。 */
  @Trace running: number = 0;
  /** 刚完成的单图数量；页签徽标在空闲时短暂显示「完成 N」。 */
  @Trace justCompleted: number = 0;
  private completedKnown: Set<string> = new Set<string>();
  private firstSync: boolean = true;
  private completedTimer: number = -1;
  @Trace queueSummary: string = '';
  /** 单图任务里「登录或权限」失败的数量；任务页据此提供登录后重试入口。 */
  @Trace authFailedCount: number = 0;
  @Trace failureSummary: string = '';

  /**
   * 对比上一轮镜像，找出刚刚完成的任务。
   *
   * 首次同步只做基线登记 —— 启动时已有的完成记录不该被当成「刚下载完」。
   */
  private detectCompleted(next: DownloadItem[]): void {
    if (this.firstSync) {
      for (const item of next) {
        if (item.status === 'completed') { this.completedKnown.add(item.id); }
      }
      this.firstSync = false;
      return;
    }
    const present: Set<string> = new Set<string>();
    let fresh: number = 0;
    for (const item of next) {
      present.add(item.id);
      if (item.status !== 'completed') { this.completedKnown.delete(item.id); continue; }
      if (this.completedKnown.has(item.id)) { continue; }
      this.completedKnown.add(item.id);
      if (item.batchId.length === 0) { fresh++; }
    }
    for (const id of this.completedKnown) {
      if (!present.has(id)) { this.completedKnown.delete(id); }
    }
    if (fresh > 0) { this.flashCompleted(fresh); }
  }

  private flashCompleted(count: number): void {
    this.justCompleted = count;
    if (this.completedTimer >= 0) { clearTimeout(this.completedTimer); }
    this.completedTimer = setTimeout((): void => {
      this.completedTimer = -1;
      this.justCompleted = 0;
    }, 6000);
  }

  floatActive(): boolean { return FLOAT_DOWNLOAD_STATE.active || FLOAT_DOWNLOAD_STATE.starting; }

  toggleFloat(): void {
    if (this.floatActive()) { FloatDownload.stop(); return; }
    FloatDownload.start(this.ui.context()).then((problem: string): void => {
      if (problem.length > 0) { this.ui.say(problem); }
    });
  }

  attach(ui: UiPort): void {
    this.ui = ui;
  }

  scrollController(): Scroller {
    return this.scroller;
  }

  markScrolled(): void {
    this.scrolled = this.scroller.currentOffset().yOffset > ScreenMetrics.scrollThreshold();
  }

  scrollToTop(): void {
    // 用 scrollEdge 而不是 scrollTo(0)：列表用 `contentStartOffset` 给浮动标题栏让位，
    // scrollTo(0) 会把内容顶到容器上沿、绕过这段让位（标题栏压住筛选行）。
    this.scroller.scrollEdge(Edge.Top);
  }

  focusFromWidget(id: string, kind: string): void {
    this.collectionFilter = '*';
    this.statusFilter = 'all';
    this.searching = false;
    this.query = '';
    this.sync();
    const key: string = kind + '|' + id;
    let index: number = -1;
    for (let row: number = 0; row < this.rows.totalCount(); row++) {
      if (this.rows.getData(row).key === key) { index = row + 1; break; }
    }
    if (index < 0) { this.ui.say('该任务已不在任务列表'); return; }
    setTimeout((): void => { this.scroller.scrollToIndex(index, true, ScrollAlign.START); }, 0);
  }

  private summaryPrefix: string = '';
  private summaryTransferring: DownloadItem[] = [];

  /** Byte progress reads only active transfers; history, rows and filter counts remain unchanged. */
  syncProgress(): void {
    let processed: number = 0; let total: number = 0; let unknown: number = 0;
    for (const item of this.summaryTransferring) {
      processed += item.processed;
      if (item.total > 0) { total += item.total; } else { unknown++; }
    }
    this.queueSummary = this.summaryPrefix + (this.summaryTransferring.length > 0
      ? ' · 正在接收 ' + formatBytes(processed)
        + (unknown === 0 && total > 0 ? ' / ' + formatBytes(total) : '（含大小未知）') : '');
  }

  /** 数据变了：重新生成每个分组的数组，让 ForEach 正确观察到跨分组的任务。 */
  sync(): void {
    this.downloads = DownloadStore.downloads.filter((item: DownloadItem): boolean => item.origin === 'download');
    this.detectCompleted(this.downloads);
    this.batches = DownloadStore.batches.slice();
    this.collections = CollectionGroups.summaries(this.downloads, DownloadStore.zips,
      this.batches, DownloadStore.collections);
    if (this.collectionFilter !== '*' && !this.collections.some((group: CollectionSummary): boolean =>
      group.id === this.collectionFilter)) { this.collectionFilter = '*'; }
    // 标题栏只在布局真正需要变化时重建：这两个布尔值不能随每次 sync 重新赋值。
    const nextShowSources: boolean = this.collections.length > 1 || this.collectionFilter !== '*';
    if (this.showSources !== nextShowSources) { this.showSources = nextShowSources; }
    const nextHasRecords: boolean = this.downloads.length > 0 || this.batches.length > 0;
    if (this.hasRecords !== nextHasRecords) { this.hasRecords = nextHasRecords; }
    this.concurrency = DownloadStore.concurrency;

    const needle: string = this.query.toLowerCase();
    const visible: DownloadItem[] = [];
    for (const item of this.downloads) {
      if (item.taskHidden) { continue; }
      if (this.collectionFilter !== '*' && item.collectionId !== this.collectionFilter) { continue; }
      if (item.batchId.length !== 0) { continue; }
      if (needle.length > 0 && item.name.toLowerCase().indexOf(needle) < 0) { continue; }
      visible.push(item);
    }
    const relevantBatches: BatchItem[] = [];
    for (const batch of this.batches) {
      if (this.collectionFilter !== '*' && batch.collectionId !== this.collectionFilter) { continue; }
      if (needle.length > 0 && batch.name.toLowerCase().indexOf(needle) < 0) { continue; }
      relevantBatches.push(batch);
    }

    const membersByBatch: Map<string, DownloadItem[]> = new Map<string, DownloadItem[]>();
    let running: number = 0;
    for (const item of this.downloads) {
      if (this.isActiveStatus(item.status)) { running++; }
      if (item.batchId.length === 0) { continue; }
      const members: DownloadItem[] = membersByBatch.get(item.batchId) ?? [];
      members.push(item);
      membersByBatch.set(item.batchId, members);
    }
    for (const batch of this.batches) {
      if (batch.status === 'downloading' || batch.status === 'packing') { running++; }
    }
    this.running = running;

    const active: DownloadItem[] = [];
    const settled: DownloadItem[] = [];
    for (const item of visible) {
      if (this.isActiveStatus(item.status)) {
        if (this.statusFilter === 'all' || this.statusFilter === 'active') { active.push(item); }
      } else if (this.isSettledStatus(item.status)) {
        if (this.statusFilter === 'all' || this.statusFilter === item.status) { settled.push(item); }
      }
    }
    this.active = active;
    this.settled = settled;
    this.settledMixed = this.computeSettledMixed(settled);

    const views: BatchView[] = [];
    for (const batch of relevantBatches) {
      if (this.statusFilter !== 'all' && this.statusFilter !== 'active' && this.statusFilter !== 'failed') { continue; }
      if (this.statusFilter === 'active' && batch.status !== 'downloading' && batch.status !== 'waiting'
        && batch.status !== 'packing') { continue; }
      if (this.statusFilter === 'failed' && batch.status !== 'failed') { continue; }
      const members: DownloadItem[] = membersByBatch.get(batch.id) ?? [];
      let done: number = 0;
      let failed: number = 0;
      for (const item of members) {
        if (item.status === 'completed') { done++; }
        else if (item.status === 'failed' || item.status === 'cancelled') { failed++; }
      }
      views.push(batchViewOf(batch, members, done, failed));
    }
    this.batchViews = views;

    this.updateSummary(visible, relevantBatches);
    this.rebuildCollectionOptions();
    this.updateRows();
  }

  private updateRows(): void {
    const rows: TaskRow[] = [];
    if (this.batchViews.length > 0) {
      const heading: TaskRow = new TaskRow();
      heading.key = 'heading|batch|' + this.batchViews.length.toString();
      heading.kind = 'heading'; heading.title = '打包任务';
      heading.count = this.batchViews.length; rows.push(heading);
      for (const batch of this.batchViews) {
        const row: TaskRow = new TaskRow();
        row.key = 'batch|' + batch.id; row.kind = 'batch'; row.batch = batch; rows.push(row);
      }
    }
    if (this.active.length > 0) {
      const heading: TaskRow = new TaskRow();
      heading.key = 'heading|active|' + this.active.length.toString();
      heading.kind = 'heading'; heading.title = '进行中';
      heading.count = this.active.length; rows.push(heading);
      for (const task of this.active) {
        const row: TaskRow = new TaskRow();
        row.key = 'task|' + task.id; row.kind = 'task'; row.task = task;
        row.state = task.status + '|' + task.path + '|' + task.stillPath + '|' + task.animated;
        rows.push(row);
      }
    }
    if (this.settled.length > 0) {
      const heading: TaskRow = new TaskRow();
      heading.title = this.settledTitle();
      heading.key = 'heading|settled|' + heading.title + '|' + this.settled.length.toString();
      heading.kind = 'heading';
      heading.count = this.settled.length;
      rows.push(heading);
      for (const task of this.settled) {
        const row: TaskRow = new TaskRow();
        row.key = 'task|' + task.id; row.kind = 'task'; row.task = task;
        row.state = task.status + '|' + task.path + '|' + task.stillPath + '|' + task.animated;
        rows.push(row);
      }
    }
    this.rows.replace(rows);
  }

  private failureKind(error: string): string {
    const value: string = (error || '').toLowerCase();
    if (/\b(401|403)\b|登录|权限|cookie|unauthorized|forbidden/.test(value)) { return '登录或权限'; }
    if (/\b(404|410)\b|链接|失效|not found/.test(value)) { return '链接失效'; }
    if (/网络|超时|连接|dns|timeout|network|socket/.test(value)) { return '网络'; }
    return '其他';
  }

  private updateSummary(visible: DownloadItem[], batches: BatchItem[]): void {
    let queued: number = 0; let downloading: number = 0; let paused: number = 0;
    let completed: number = 0; let failed: number = 0; let cancelled: number = 0;
    let authFailed: number = 0;
    let activeItems: number = 0;
    this.summaryTransferring = [];
    const reasons: Map<string, number> = new Map<string, number>();
    for (const item of visible) {
      if (!this.isSettledStatus(item.status)) { activeItems++; }
      if (item.status === 'queued' || item.status === 'starting' || item.status === 'waiting') { queued++; }
      else if (item.status === 'running') {
        downloading++;
        this.summaryTransferring.push(item);
      } else if (item.status === 'paused') { paused++; }
      else if (item.status === 'completed') { completed++; }
      else if (item.status === 'cancelled') { cancelled++; }
      else if (item.status === 'failed') {
        failed++;
        const kind: string = this.failureKind(item.error);
        reasons.set(kind, (reasons.get(kind) ?? 0) + 1);
        if (kind === '登录或权限') { authFailed++; }
      }
    }
    let activeBatches: number = 0;
    for (const batch of batches) {
      if (batch.status === 'failed') {
        failed++;
        const kind: string = this.failureKind(batch.error);
        reasons.set(kind, (reasons.get(kind) ?? 0) + 1);
      } else if (batch.status === 'waiting') { queued++; activeBatches++; }
      else if (batch.status === 'downloading' || batch.status === 'packing') { downloading++; activeBatches++; }
    }
    this.statusCounts = [visible.length + batches.length, activeItems + activeBatches,
      completed, failed, cancelled];
    this.authFailedCount = authFailed;
    this.summaryVisible = queued + downloading + paused + failed > 0;
    this.summaryPrefix = '等待 ' + queued.toString() + ' · 处理中 ' + downloading.toString()
      + ' · 暂停 ' + paused.toString() + ' · 完成 ' + completed.toString()
      + ' · 失败 ' + failed.toString();
    this.syncProgress();
    const parts: string[] = [];
    for (const kind of ['登录或权限', '链接失效', '网络', '其他']) {
      const count: number = reasons.get(kind) ?? 0;
      if (count > 0) { parts.push(kind + ' ' + count.toString()); }
    }
    this.failureSummary = parts.join(' · ');
  }

  retryAllFailed(): void {
    const taskIds: string[] = this.downloads.filter((item: DownloadItem): boolean =>
      !item.taskHidden && item.batchId.length === 0 && item.status === 'failed'
      && (this.collectionFilter === '*' || item.collectionId === this.collectionFilter))
      .map((item: DownloadItem): string => item.id);
    const batchIds: string[] = this.batches.filter((batch: BatchItem): boolean =>
      batch.status === 'failed' && (this.collectionFilter === '*' || batch.collectionId === this.collectionFilter))
      .map((batch: BatchItem): string => batch.id);
    const count: number = taskIds.length + batchIds.length;
    if (count === 0) { this.ui.say('当前筛选范围没有失败任务'); return; }
    this.ui.confirm('重试失败任务', '将重试当前筛选范围内的 ' + taskIds.length.toString() + ' 个单图任务与 '
      + batchIds.length.toString() + ' 个打包批次。', '重试', (): void => {
        let retried: number = 0;
        for (const id of batchIds) {
          const batch: BatchItem | undefined = DownloadStore.batches.find((item: BatchItem): boolean => item.id === id);
          if (batch !== undefined && batch.status === 'failed' && DownloadStore.retryBatch(id)) { retried++; }
        }
        for (const id of taskIds) {
          const item: DownloadItem | undefined = DownloadStore.downloads.find((value: DownloadItem): boolean => value.id === id);
          if (item !== undefined && item.status === 'failed' && DownloadStore.retry(item)) { retried++; }
        }
        this.ui.say('已重试 ' + retried.toString() + ' 项，跳过 ' + (count - retried).toString() + ' 项');
      });
  }

  /** 用户已在来源页完成登录后，重试当前筛选范围内登录 / 权限失败的单图任务。 */
  retryAuthFailed(): void {
    const ids: string[] = this.downloads.filter((item: DownloadItem): boolean =>
      !item.taskHidden && item.batchId.length === 0 && item.status === 'failed'
      && failureKindOf(item.error) === 'auth'
      && (this.collectionFilter === '*' || item.collectionId === this.collectionFilter))
      .map((item: DownloadItem): string => item.id);
    if (ids.length === 0) { this.ui.say('当前筛选范围没有需要重新登录的任务'); return; }
    this.ui.confirm('重试登录失败任务',
      '请确认已在来源页完成登录。将重试 ' + ids.length.toString() + ' 个登录或权限失败的任务。', '重试', (): void => {
        let retried: number = 0;
        for (const id of ids) {
          const item: DownloadItem | undefined = DownloadStore.downloads.find((value: DownloadItem): boolean => value.id === id);
          if (item !== undefined && item.status === 'failed' && DownloadStore.retry(item)) { retried++; }
        }
        this.ui.say('已重试 ' + retried.toString() + ' 项，跳过 ' + (ids.length - retried).toString() + ' 项');
      });
  }

  setCollectionFilter(id: string): void { this.collectionFilter = id; this.sync(); }
  setStatusFilter(value: string): void { this.statusFilter = value; this.sync(); }

  hideTask(item: DownloadItem): void {
    this.ui.say(DownloadStore.hideTask(item) ? '已移出任务页，素材仍在图库' : '当前任务无法移出');
  }

  cleanableCount(): number {
    return this.downloads.filter((item: DownloadItem): boolean =>
      !item.taskHidden && item.batchId.length === 0 &&
      (this.collectionFilter === '*' || item.collectionId === this.collectionFilter) &&
      (item.status === 'completed' || item.status === 'cancelled')).length;
  }

  /** 「清空全部任务记录」能移出多少条：不按来源筛选，失败任务也算。 */
  hideableCount(): number {
    return this.downloads.filter((item: DownloadItem): boolean =>
      !item.taskHidden && item.batchId.length === 0 &&
      (item.status === 'completed' || item.status === 'cancelled' || item.status === 'failed')).length;
  }

  clearFinished(): void {
    const count: number = this.cleanableCount();
    if (count === 0) { this.ui.say('没有可清理的已完成或已取消任务'); return; }
    this.ui.confirm('清理已完成与已取消', '将从任务页移出 ' + count.toString() +
      ' 条记录，下载文件仍保留在图库。失败任务继续显示。', '清理', (): void => {
        this.ui.say('已移出 ' + DownloadStore.hideFinishedTasks(this.collectionFilter).toString() + ' 条任务');
      }, true);
  }

  selectedCollection(): CollectionSummary | undefined {
    return this.collections.find((group: CollectionSummary): boolean => group.id === this.collectionFilter);
  }

  /** 标题行是否显示来源下拉；读稳定字段，避免任务状态刷新反复唤起标题重建。 */
  showCollections(): boolean {
    return this.showSources;
  }

  /** 只有单任务和打包批次都没有卡片时才显示空态。 */
  isEmpty(): boolean {
    return this.active.length === 0 && this.settled.length === 0 && this.batchViews.length === 0;
  }

  /** 标题副标题：搜索优先；其次进行中；没有进行中时如实说明已结束数量。 */
  caption(): string {
    if (this.searching) {
      if (this.query.length === 0) { return '输入文件名搜索'; }
      const matched: number = this.active.length + this.settled.length + this.batchViews.length;
      return matched > 0 ? '搜索到 ' + matched.toString() + ' 条' : '没有匹配的任务';
    }
    if (this.statusFilter !== 'all') {
      return '筛选结果 ' + (this.active.length + this.settled.length + this.batchViews.length).toString() + ' 条';
    }
    if (this.running > 0) {
      return this.running.toString() + ' 个任务进行中 · 并发 ' + this.concurrency.toString();
    }
    if (this.settled.length > 0) {
      return '无进行中 · 已结束 ' + this.settled.length.toString();
    }
    if (this.batchViews.length > 0) {
      return '有打包任务待处理';
    }
    return '队列为空';
  }

  setConcurrency(value: number): void {
    DownloadStore.setConcurrency(Math.round(value));
  }

  /** 只把卡片移出任务页：记录与文件都保留，图片仍能在图库查看。 */
  confirmClearTasks(): void {
    const count: number = this.hideableCount();
    if (count === 0) { this.ui.say('没有可清空的任务记录'); return; }
    this.ui.confirm('清空全部任务记录', '将从任务页移出 ' + count.toString() +
      ' 条记录，图片与压缩包仍保留在图库，可随时查看或删除。进行中的任务不受影响；' +
      '失败任务也会一并移出，如需重试可在发现页重新下载。', '移出', (): void => {
        this.ui.say('已移出 ' + DownloadStore.hideAllTasks().toString() + ' 条任务记录，素材仍在图库');
      }, true);
  }

  cancel(task: DownloadItem): void {
    DownloadStore.cancel(task);
    this.ui.say('已取消 ' + task.name);
  }

  async pause(task: DownloadItem): Promise<void> {
    this.ui.say(await DownloadStore.pause(task) ? '已暂停 ' + task.name : '暂停失败，请重试');
  }

  async resume(task: DownloadItem): Promise<void> {
    this.ui.say(await DownloadStore.resume(task) ? '已请求继续，服务器可能从头发送文件' : '继续失败，请重试');
  }

  retryDelivery(task: DownloadItem): void {
    if (task.receipt.status === 'interrupted') {
      this.ui.confirm('再次另存', '上次保存结果未确认。请先检查目标位置，避免产生重复副本。', '仍要另存',
        (): void => { DownloadStore.retryDelivery(task); });
      return;
    }
    DownloadStore.retryDelivery(task);
  }

  retry(task: DownloadItem): void {
    this.ui.say(DownloadStore.retry(task) ? '重新加入队列' : '任务尚未准备好重试');
  }

  /**
   * 登录 / 防盗链类失败：回到发现页打开来源网页，登录后用户可回来重试。
   */
  openSource(task: DownloadItem): void {
    if (!task.sourcePage.startsWith('http')) {
      this.ui.say('这条记录没有可打开的来源网页');
      return;
    }
    this.ui.openSourcePage(task.sourcePage);
  }

  /** 写盘 / 权限类失败：把用户送到设置页检查下载位置。 */
  openStorageSettings(): void {
    this.ui.switchTab(TAB_SETTINGS);
    this.ui.say('请检查下载位置与目录授权');
  }

  /**
   * 仅 Wi-Fi 等待中的任务改用移动网络。
   *
   * 系统下载的网络策略在创建请求时定死，切网只能重新创建请求，因此会从头下载；
   * 确认框先把这一点说清楚。
   */
  retryMobile(task: DownloadItem): void {
    this.ui.confirm('使用移动网络', '本次任务将改用移动网络并从头重新下载，已接收的进度会丢弃。',
      '继续下载', (): void => {
        DownloadStore.retryOnMobile(task).then((ok: boolean): void => {
          this.ui.say(ok ? '已改用移动网络，正在重新下载' : '当前任务无法切换网络');
        });
      });
  }

  retryBatch(batch: BatchView): void {
    this.ui.say(DownloadStore.retryBatch(batch.id) ? '重新打包 ' + batch.name : '批次尚未准备好重试');
  }

  dismissBatch(batch: BatchView): void {
    DownloadStore.dismissBatch(batch.id);
    this.ui.say('已解散 ' + batch.name + '，图片回到任务列表');
  }

  /** 任务卡：点缩略图看大图；任务页不给改名，也只给这一张（预览页里滑不动）。 */
  openTask(task: DownloadItem): void {
    if (task.status !== 'completed') {
      // 未完成记录没有本地文件，远程裸地址在防盗链站点会直接显示“图片源不可用”，
      // 与发现页带 Cookie / Referer 的预览不一致；这里改成明确的进度 / 取消出口。
      if (this.isActiveStatus(task.status)) {
        this.ui.confirm('图片正在下载', '下载完成前无法查看大图。当前已接收 '
          + formatBytes(task.processed) + '，可以继续等待，或取消这次下载。', '取消下载',
          (): void => { this.cancel(task); });
      } else {
        this.ui.say('这张图片没有下载成功，重新下载后才能查看大图');
      }
      return;
    }
    this.ui.openViewer(task, false, [task.id], '');
  }

  /**
   * 打包卡：取这个批次里的一张成员图进预览。成员图已经被打包掉的批次不会出现在任务页
   * （打成功的批次已经变成压缩包）。
   */
  openBatch(batch: BatchView): void {
    const member: DownloadItem | undefined =
      this.downloads.find((item: DownloadItem): boolean => item.batchId === batch.id);
    if (member === undefined) {
      this.ui.say('这个批次里还没有可以预览的图片');
      return;
    }
    this.ui.openViewer(member, false, [member.id], '');
  }

  /** 跳到图库并在搜索框里定位这条任务对应的文件名（去掉扩展名）。 */
  locate(task: DownloadItem): void {
    this.ui.focusLibrary(task.name.replace(new RegExp('\\.[^.]+$'), ''));
    this.ui.say('已在图库中定位');
  }
}
