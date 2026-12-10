import { Layout } from '../theme/UiValues';
import { webview } from '@kit.ArkWeb';
import { fileUri } from '@kit.CoreFileKit';
import { DownloadItem, PictureItem } from '../model/Models';
import { PreviewAsset } from '../model/PreviewAsset';
import { TAB_TASKS } from '../model/Navigation';
import { DownloadStore } from '../service/DownloadStore';
import { DeliveryTarget } from '../service/Delivery';
import { pickFolder, FolderChoice } from '../service/FileActions';
import { DOWNLOAD_LOCATIONS } from '../model/SettingsOptions';
import { AdmissionResult, DownloadAdmission, DownloadPresence, DownloadPresenceIndex } from '../service/DownloadAdmission';
import { LIBRARY_CATALOG } from '../service/LibraryCatalog';
import { BrowserCollection, BrowserData, BrowserEntry } from '../service/BrowserCollection';
import { BatchCheckKind, BatchLinkCheck, BatchLinks, BatchLinkReport, BatchLinkRow, BatchLinkStatus, BatchProbeToken } from '../service/BatchLinks';
import { BatchLinkProbe } from '../service/BatchLinkProbe';
import { BatchPageGroup, BatchPageGroups, BatchPageDownload } from '../service/BatchPageGroups';
import { BatchPageQueue, BATCH_PAGE_CONCURRENCY } from '../service/BatchPageQueue';
import { BatchPageResolver } from '../service/BatchPageResolver';
import { Clipboard } from '../service/Clipboard';
import { MediaFormat } from '../service/MediaFormat';
import { PictureFactory, ScanImage } from '../service/PictureFactory';
import { PictureFilters } from '../service/PictureFilters';
import { PageScanner, ScanData, ScanEvents, ScanProtocol, ScanStrategies } from '../service/PageScanner';
import { PageExpansion, ExpansionStep } from '../service/PageExpansion';
import { ScanUpgrader } from '../service/ScanUpgrader';
import { WeiboLivePhotos } from '../service/WeiboLivePhotos';
import { SizeArbiter } from '../service/SizeArbiter';
import { AuthenticatedPreview, PreviewResult } from '../service/AuthenticatedPreview';
import { PreviewLoadProgress } from '../model/PreviewLoadProgress';
import { LocalPreview, LocalPreviewFile } from '../service/LocalPreview';
import { UiPort } from '../service/UiPort';
import { SiteSession } from '../service/SiteSession';
import { WebIdentity } from '../service/WebIdentity';
import { ScreenMetrics } from '../theme/Metrics';
import { formatBytes } from '../theme/Tokens';
import { ResponsiveLayout } from '../util/ResponsiveLayout';
import { ScrollAnchorRestorer } from '../util/ScrollAnchor';
import { DiscoverFlowRow, DiscoverFlowRows } from './DiscoverFlowRows';

/**
 * 「发现」页的 ViewModel：地址栏 + 内嵌浏览器 + 扫描结果 + 选择与入队。
 *
 * 这一页原来的状态与逻辑（地址、页面标题、图片列表、选中计数、扫描中、模式、以及
 * 扫描重试循环与剪贴板读取）全部散在 Index 里。现在：
 *
 * - 扫描的**重试与稳定判定**交给 `service/PageScanner`（模板方法 + 策略）；
 * - `PictureItem` 的构造与按 url 合并交给 `service/PictureFactory`（工厂方法）；
 * - 剪贴板权限流程交给 `service/Clipboard`（门面）；
 * - 这里只留「这一页此刻是什么状态、用户点了之后该变成什么」。
 *
 * `browser` 与 `scroller` 是必须**先于首次 build** 存在的对象，所以在字段上直接建；
 * 它们是普通成员而不是状态 —— 组件重建时不该换控制器（换了浏览器里的网页就白加载了）。
 */
@ObservedV2
export class DiscoverViewModel {
  private ui: UiPort = new UiPort();
  readonly flowRows: DiscoverFlowRows = new DiscoverFlowRows();
  @Trace flowSections: WaterFlowSections = new WaterFlowSections();
  private flowSectionSignature: string = '';
  private layoutWidth: number = 0;
  /** 当前首个可见行的下标与「正在恢复」标记：断点重排后按 key 找回位置。 */
  private firstVisibleFlowIndex: number = 0;
  private readonly anchor: ScrollAnchorRestorer = new ScrollAnchorRestorer();

  /** Resolve a result into the local/remote asset shown by preview tools and comparison. */
  previewAsset(item: PictureItem): PreviewAsset {
    const result: PreviewAsset = new PreviewAsset();
    result.id = item.uid;
    result.name = item.name;
    result.url = item.url;
    result.src = item.url;
    result.sourcePage = this.pageUrl;
    result.width = item.width;
    result.height = item.height;
    const local: LocalPreviewFile | undefined = LocalPreview.find(item.url, item.kind, DownloadStore.downloads);
    if (local !== undefined) {
      result.localPath = item.kind === 'livephoto' ? local.stillPath : local.path;
      result.src = result.localPath.length > 0 ? fileUri.getUriFromPath(result.localPath) : '';
      result.bytes = local.size;
      result.downloaded = true;
      const record = DownloadStore.downloads.find((value): boolean => value.url === item.url
        && value.kind === item.kind && value.path === local.path
        && value.status === 'completed');
      result.downloadedAt = record?.finishedAt ?? 0;
      result.animated = local.animated;
      result.libraryId = record === undefined ? '' : LIBRARY_CATALOG.assetForPreview([record], item.url, item.kind);
    }
    if (item.uid === this.inspectedPicture?.uid) {
      result.src = this.previewUri || item.url;
      result.localPath = this.previewLocalPath;
      result.bytes = this.inspectionBytes;
      if (local === undefined || result.localPath !== (item.kind === 'livephoto' ? local.stillPath : local.path)) {
        result.libraryId = '';
      }
    }
    return result;
  }
  private browser: webview.WebviewController = new webview.WebviewController();
  private initialPageFinished: boolean = false;
  private pendingBrowserUrl: string = '';
  /** 直链结果显示时，忽略旧 Web 页晚到的导航/扫描回调。 */
  private directLinkActive: boolean = false;
  private scroller: Scroller = new Scroller();
  private scanner: PageScanner = new PageScanner();
  private preview: AuthenticatedPreview = new AuthenticatedPreview();
  /** 预览的浏览顺序与相邻预取队列；只预取上一张 / 下一张，当前张优先。 */
  private previewOrder: string[] = [];
  private prefetchQueue: string[] = [];
  private prefetching: boolean = false;
  private prefetchGeneration: number = 0;
  private thumbnailByUid: Map<string, string> = new Map<string, string>();
  private inspectionGeneration: number = 0;

  rememberThumbnail(uid: string, url: string, uri: string): void {
    if (!this.pictures.some((item: PictureItem): boolean => item.uid === uid && item.url === url)) { return; }
    this.thumbnailByUid.delete(uid);
    this.thumbnailByUid.set(uid, uri);
    while (this.thumbnailByUid.size > 128) {
      const oldest: string | undefined = this.thumbnailByUid.keys().next().value;
      if (oldest === undefined) { break; }
      this.thumbnailByUid.delete(oldest);
    }
  }

  thumbnailFor(uid: string): string { return this.thumbnailByUid.get(uid) ?? ''; }

  gridThumbnailSource(item: PictureItem): string {
    const local: LocalPreviewFile | undefined = LocalPreview.find(item.url, item.kind, this.downloadSnapshot);
    const path: string = item.kind === 'livephoto' ? local?.stillPath ?? '' : local?.path ?? '';
    if (path.length > 0) {
      try { return fileUri.getUriFromPath(path); } catch (error) {}
    }
    return item.url;
  }
  private expansion: PageExpansion = new PageExpansion();
  private expansionGeneration: number = 0;
  @Trace expanding: boolean = false;
  @Trace expansionAdded: number = 0;
  @Trace expansionMessage: string = '';

  @Trace address: string = '';
  @Trace pageUrl: string = '';
  @Trace pageTitle: string = '';
  @Trace browserProblem: string = '';
  /** 当前网页看起来是登录 / 安全验证墙，由扫描脚本识别。 */
  @Trace loginWall: boolean = false;
  @Trace browserPanel: string = '';
  @Trace history: BrowserEntry[] = [];
  @Trace bookmarks: BrowserEntry[] = [];
  @Trace pictures: PictureItem[] = [];
  @Trace filterFormat: string = '';
  @Trace filterWidth: string = '';
  @Trace filterHeight: string = '';
  @Trace filterUrl: string = '';
  @Trace filterText: string = '';
  @Trace onlyNew: boolean = false;
  @Trace selectionOnly: boolean = false;
  @Trace sortOrder: string = 'page';
  @Trace nameMode: string = 'original';
  @Trace reviewKind: string = '';
  @Trace reviewLocation: string = 'app';
  @Trace reviewFolderUri: string = '';
  @Trace reviewFolderName: string = '';
  @Trace reviewLocationRevision: number = 0;
  @Trace reviewUrl: string = '';
  @Trace reviewIds: string[] = [];
  @Trace reviewAllowCompleted: boolean = false;
  @Trace reviewChanged: boolean = false;
  @Trace reviewPicking: boolean = false;
  @Trace reviewPictureName: string = '';
  @Trace scannedQuality: string = '';
  @Trace rescanLostSelection: number = 0;
  private reviewSignatureAtOpen: string = '';
  private reviewGeneration: number = 0;
  @Trace downloadSnapshot: DownloadItem[] = [];
  @Trace quickFilter: string = '';
  @Trace batchText: string = '';
  @Trace batchProbing: boolean = false;
  @Trace batchProbeDone: number = 0;
  @Trace batchProbeTotal: number = 0;
  @Trace batchProbeNote: string = '';
  @Trace batchChecks: BatchLinkCheck[] = [];
  /** 'edit' | 'review'：review 时只展示确认列表，不再改文本。 */
  @Trace batchStage: string = 'edit';
  @Trace batchReview: BatchLinkReport = new BatchLinkReport();
  @Trace batchReviewZip: boolean = false;
  private batchProbeGeneration: number = 0;
  private batchToken: BatchProbeToken | undefined = undefined;
  private batchQueue: BatchPageQueue = new BatchPageQueue();
  @Trace private batchResolvers: BatchPageResolver[] = BatchPageResolver.pool(BATCH_PAGE_CONCURRENCY);
  @Trace private batchResolverEpoch: number = 0;
  private batchResolveGeneration: number = 0;
  @Trace batchGroups: BatchPageGroup[] = [];
  @Trace batchResolving: boolean = false;
  @Trace batchHandling: boolean = false;
  @Trace inspectedUid: string = '';
  @Trace inspectionBytes: number = 0;
  @Trace inspectionLoading: boolean = false;
  @Trace previewUri: string = '';
  @Trace previewFailure: string = '';
  @Trace previewDownloadQueued: boolean = false;
  @Trace previewMessage: string = '';
  @Trace previewLoading: boolean = false;
  @Trace previewPhase: string = 'idle';
  @Trace previewReceived: number = 0;
  @Trace previewTotal: number = 0;

  @Computed
  get previewLoadTitle(): string {
    return this.previewPhase === 'decoding' ? '正在准备图片'
      : this.previewPhase === 'receiving' ? '正在加载图片' : '正在连接来源';
  }

  @Computed
  get previewLoadDetail(): string {
    if (this.previewPhase === 'decoding') { return '文件已收到，正在准备清晰画面…'; }
    if (this.previewReceived <= 0) { return '连接后将显示加载进度，可随时取消'; }
    return '已接收 ' + formatBytes(this.previewReceived)
      + (this.previewTotal > 0 ? ' / ' + formatBytes(this.previewTotal) : ' · 总大小未知');
  }

  @Computed
  get previewPercent(): number {
    return this.previewTotal > 0 ? Math.min(100, Math.floor(this.previewReceived * 100 / this.previewTotal)) : 0;
  }
  @Trace previewFromLocal: boolean = false;
  @Trace previewLocalPath: string = '';
  @Trace previewMotionPath: string = '';
  @Trace previewLocalAnimated: boolean = false;
  @Computed
  get batchReport(): BatchLinkReport {
    return BatchLinks.merge(BatchLinks.parse(this.batchText), this.batchChecks);
  }

  /** 编辑态的一行摘要；数量都以当前行状态为准。 */
  @Computed
  get batchSummary(): string {
    const report: BatchLinkReport = this.batchReport;
    let text: string = '可导入 ' + report.urls.length.toString() + ' 条';
    if (report.pages > 0) { text += ' · 网页 ' + report.pages.toString() + ' 条'; }
    if (report.pending > 0) {
      text += '（含待确认 ' + report.pending.toString() + ' 条）';
    }
    if (report.duplicates > 0) {
      text += ' · 重复 ' + report.duplicates.toString();
    }
    if (report.invalid > 0) {
      text += ' · 无效 ' + report.invalid.toString();
    }
    return text;
  }

  @Computed
  get batchProbeLabel(): string {
    if (this.batchProbing) {
      return '正在检查待确认链接 ' + this.batchProbeDone.toString() + '/' + this.batchProbeTotal.toString();
    }
    return this.batchProbeNote;
  }

  @Computed
  get batchReviewSummary(): string {
    const done: number = this.batchGroups.filter((group: BatchPageGroup): boolean =>
      group.status === 'ready' || group.status === 'failed').length;
    return (this.batchResolving ? '正在解析 ' + done.toString() + '/' + this.batchGroups.length.toString() + ' · ' : '')
      + '已选 ' + this.batchSelectedCount.toString() + ' 张 · 可加入 ' + this.batchEligibleCount.toString() + ' 张'
      + ' · 跳过 ' + Math.max(0, this.batchSelectedCount - this.batchEligibleCount).toString() + ' 张'
      + (this.batchReviewZip ? ' · 每个网页一个 ZIP' : ' · 单图下载');
  }

  /** 已选但不会加入任务的数量（已下载、下载中或本次选择内重复）。 */
  @Computed
  get batchSkippedCount(): number {
    return Math.max(0, this.batchSelectedCount - this.batchEligibleCount);
  }

  /** 审核态的保存方式文案；审核阶段沿用进入时的模式快照。 */
  @Computed
  get batchModeLabel(): string {
    return this.batchReviewZip ? '每个网页一个 ZIP' : '单图下载';
  }

  @Computed
  get batchSelectedCount(): number { return BatchPageGroups.count(this.batchGroups); }

  @Computed
  get batchEligibleCount(): number {
    const pictures: PictureItem[] = [];
    for (const job of BatchPageGroups.downloads(this.batchGroups)) {
      for (const picture of job.pictures) { pictures.push(picture); }
    }
    return DownloadAdmission.plan(pictures, this.downloadSnapshot,
      (path: string): boolean => DownloadStore.exists(path)).result.added;
  }

  batchBrowsers(): BatchPageResolver[] { return this.batchResolvers; }

  /** Web 挂载 key：重新打开批量页时必须变化，否则会复用已解绑的 controller。 */
  batchBrowserKey(index: number): string {
    return index.toString() + '@' + this.batchResolverEpoch.toString();
  }

  private resetBatchResolvers(): void {
    this.batchResolvers = BatchPageResolver.pool(BATCH_PAGE_CONCURRENCY);
    this.batchResolverEpoch++;
  }

  private cancelBatchPages(): void {
    this.batchResolveGeneration++;
    this.batchQueue.cancel();
    const clear: boolean = this.batchResolving || this.batchHandling || this.batchGroups.length > 0;
    for (const resolver of this.batchResolvers) {
      if (clear) { resolver.clear(); } else { resolver.cancel(); }
    }
    this.batchResolving = false; this.batchHandling = false;
    for (const group of this.batchGroups) {
      if (group.status === 'loading') { group.status = 'waiting'; group.message = '解析已停止，可重试'; }
    }
  }

  stopBatchPages(): void { this.cancelBatchPages(); }

  toggleBatchPicture(groupId: string, uid: string): void {
    const group: BatchPageGroup | undefined = this.batchGroups.find((item: BatchPageGroup): boolean => item.id === groupId);
    const picture: PictureItem | undefined = group?.pictures.find((item: PictureItem): boolean => item.uid === uid);
    if (picture !== undefined) { picture.selected = !picture.selected; }
  }

  selectBatchGroup(group: BatchPageGroup): void {
    const all: boolean = group.pictures.every((picture: PictureItem): boolean => picture.selected);
    for (const picture of group.pictures) { picture.selected = !all; }
  }

  async retryBatchPage(group: BatchPageGroup): Promise<void> {
    if (this.batchResolving) { return; }
    this.batchHandling = false;
    group.status = 'waiting';
    await this.resolveBatchPages([group]);
  }

  openBatchPage(group: BatchPageGroup): void {
    if (this.batchResolving || group.inputUrl.length === 0) { return; }
    this.cancelBatchPages();
    if (this.batchResolvers.length === 0) { this.resetBatchResolvers(); }
    this.batchHandling = true;
    // Keep this Web visible for human login/verification, without calling visit() or closing review.
    this.batchResolvers[0].openForHandling(group.inputUrl);
  }

  finishBatchHandling(): void {
    if (this.batchResolvers.length > 0) { this.batchResolvers[0].clear(); }
    this.batchHandling = false;
  }

  importPendingAsDirect(group: BatchPageGroup): void {
    if (this.batchResolving || group.kind !== 'pending') { return; }
    group.pictures = [PictureFactory.fromUrl(group.inputUrl)];
    group.kind = 'direct'; group.status = 'ready'; group.message = '类型待确认，将尝试直链下载';
  }

  private async resolveBatchPages(groups: BatchPageGroup[]): Promise<void> {
    const generation: number = ++this.batchResolveGeneration;
    this.batchResolving = true;
    const quality: string = DownloadStore.pictureQuality;
    try {
      await this.batchQueue.runParallel(groups,
        (group: BatchPageGroup, slot: number) => this.batchResolvers[slot].resolve(group, quality),
        (): void => {}, BATCH_PAGE_CONCURRENCY);
    } finally {
      if (generation === this.batchResolveGeneration) { this.batchResolving = false; }
    }
  }

  @Computed
  get batchReviewExcluded(): string {
    const report: BatchLinkReport = this.batchReview;
    if (report.duplicates === 0 && report.invalid === 0) {
      return '';
    }
    let text: string = '已排除';
    if (report.duplicates > 0) {
      text += '重复 ' + report.duplicates.toString() + ' 条';
    }
    if (report.invalid > 0) {
      text += (report.duplicates > 0 ? '、' : '') + '无效 ' + report.invalid.toString() + ' 条';
    }
    return text;
  }
  @Computed
  get inspectedPicture(): PictureItem | undefined {
    return this.pictures.find((item: PictureItem): boolean => item.uid === this.inspectedUid);
  }
  @Computed
  get featuredPicture(): PictureItem | undefined {
    return PictureFilters.suggested(this.visiblePictures);
  }
  @Computed
  get visiblePictures(): PictureItem[] {
    const width: number = PictureFilters.minimum(this.filterWidth);
    const height: number = PictureFilters.minimum(this.filterHeight);
    const result: PictureItem[] = this.pictures.filter((item: PictureItem): boolean =>
      PictureFilters.matches(item, this.filterFormat, width, height, this.filterUrl, this.quickFilter, this.filterText)
        && (!this.onlyNew || this.downloadState(item) === 'new') && (!this.selectionOnly || item.selected));
    if (this.sortOrder === 'name') { return result.sort((a: PictureItem, b: PictureItem): number =>
      a.name.localeCompare(b.name)); }
    if (this.sortOrder === 'size') { return result.sort((a: PictureItem, b: PictureItem): number =>
      (b.width * b.height) - (a.width * a.height)); }
    return result;
  }

  @Monitor('pictures', 'filterFormat', 'filterWidth', 'filterHeight', 'filterUrl', 'filterText',
    'onlyNew', 'selectionOnly', 'sortOrder', 'quickFilter', 'downloadSnapshot')
  private onFlowInputsChanged(monitor: IMonitor): void { this.updateFlowRows(); }

  private updateFlowRows(): void {
    const rows: DiscoverFlowRow[] = [];
    const sections: SectionOptions[] = [];
    const header: DiscoverFlowRow = new DiscoverFlowRow();
    header.key = 'header'; header.kind = 'header'; rows.push(header);
    sections.push({ itemsCount: 1, crossCount: 1 });

    const visible: PictureItem[] = this.visiblePictures;
    if (visible.length > 0) {
      for (let index: number = 0; index < visible.length; index++) {
        const row: DiscoverFlowRow = new DiscoverFlowRow();
        row.key = 'image|' + visible[index].uid;
        row.kind = 'image'; row.index = index; row.picture = visible[index]; rows.push(row);
      }
      sections.push({ itemsCount: visible.length,
        crossCount: ResponsiveLayout.discoverColumns(this.layoutWidth), columnsGap: Layout.gridGap, rowsGap: Layout.gridGap,
        margin: { top: 8 } });
    } else if (this.pictures.length > 0) {
      const empty: DiscoverFlowRow = new DiscoverFlowRow();
      empty.key = 'empty'; empty.kind = 'empty'; rows.push(empty);
      sections.push({ itemsCount: 1, crossCount: 1, margin: { top: 8 } });
    }

    const signature: string = sections.map((section: SectionOptions): string =>
      section.itemsCount.toString() + ':' + section.crossCount?.toString()).join('|');
    if (signature !== this.flowSectionSignature) {
      const next: WaterFlowSections = new WaterFlowSections();
      next.splice(0, 0, sections);
      this.flowSectionSignature = signature;
      this.flowSections = next;
    }
    this.flowRows.replace(rows);
  }

  setLayoutWidth(width: number): void {
    const previous: number = ResponsiveLayout.discoverColumns(this.layoutWidth);
    const next: number = ResponsiveLayout.discoverColumns(width);
    this.layoutWidth = width;
    if (previous === next) { return; }
    const anchor: string = this.anchor.capture(this.flowRows, this.firstVisibleFlowIndex);
    this.updateFlowRows();
    this.anchor.restore(this.flowRows, anchor, (index: number): void => {
      try { this.scroller.scrollToIndex(index, false, ScrollAlign.START); } catch (error) {}
    });
  }

  /** 图库/发现共用：WaterFlow 的 `onScrollIndex` 只记下标，真正的锚点是行 key。 */
  noteVisibleIndex(first: number): void {
    if (this.anchor.restoring()) { return; }
    this.firstVisibleFlowIndex = first;
  }

  namePreview(): string[] {
    return DownloadStore.previewNames(this.pictures, this.pageUrl, this.pageTitle, this.mode === 'zip', this.nameMode);
  }

  reviewResult(): AdmissionResult {
    return DownloadAdmission.plan(this.pictures, DownloadStore.downloads,
      (path: string): boolean => DownloadStore.exists(path)).result;
  }

  reviewSignature(): string {
    const chosen: string = this.pictures.filter((item: PictureItem): boolean => item.selected)
      .map((item: PictureItem): string => item.uid + ':' + item.url + ':' + item.kind + ':' + item.name).join('|');
    const result: AdmissionResult = this.reviewResult();
    return chosen + '#' + [result.added, result.skippedActive, result.skippedCompleted, result.skippedRepeated,
      this.mode, this.nameMode, this.pageTitle, this.pageUrl, DownloadStore.downloadLocation,
      DownloadStore.customDirUri, DownloadStore.customDirName].join('|') + '#'
      + DownloadStore.downloads.map((item: DownloadItem): string =>
        item.id + ':' + item.status + ':' + item.path).join('|');
  }

  reviewLocationLabel(): string {
    if (this.reviewLocation === 'custom') { return this.reviewFolderName || '自定义目录'; }
    return DOWNLOAD_LOCATIONS.label(this.reviewLocation);
  }

  private destinationText(location: string, folderName: string, zipped: boolean, live: boolean): string {
    if (location === 'gallery') {
      if (zipped) { return live ? 'ZIP 留在应用内；实况照片另存到系统相册'
        : 'ZIP 留在应用内（压缩包不存入系统相册）'; }
      return '系统相册';
    }
    if (location === 'custom') { return folderName || '自定义目录'; }
    return '应用文件';
  }

  reviewDestinationLabel(): string {
    const zipped: boolean = (this.reviewKind === 'selection' || this.reviewKind === 'previewSelection')
      ? this.mode === 'zip' : this.reviewKind === 'batch' && this.batchReviewZip;
    const live: boolean = this.reviewKind === 'batch'
      ? this.batchGroups.some((group: BatchPageGroup): boolean => group.pictures.some((item: PictureItem): boolean =>
        item.selected && item.kind === 'livephoto'))
      : this.reviewKind === 'previewSelection'
        ? this.pictures.some((item: PictureItem): boolean => this.reviewIds.includes(item.uid)
          && item.selected && item.kind === 'livephoto') : this.selectedLivePhotoCount() > 0;
    return this.destinationText(this.reviewLocation, this.reviewFolderName, zipped, live);
  }

  reviewCanSubmit(): boolean {
    if (this.reviewPicking) { return false; }
    if (this.reviewKind === 'selection') { return this.reviewResult().added > 0; }
    if (this.reviewKind === 'batch') { return this.batchEligibleCount > 0 && !this.batchResolving; }
    if (this.reviewKind === 'previewSelection') { return this.previewEligibleCount(this.reviewIds) > 0; }
    return this.reviewKind.length > 0;
  }

  private startReview(kind: string): void {
    this.reviewGeneration++;
    this.reviewPicking = false;
    if (kind !== 'quick' && kind !== 'inspected') { this.reviewAllowCompleted = false; }
    this.reviewLocation = DownloadStore.downloadLocation;
    this.reviewFolderUri = DownloadStore.customDirUri;
    this.reviewFolderName = DownloadStore.customDirName;
    this.reviewLocationRevision++;
    this.reviewChanged = false;
    this.reviewSignatureAtOpen = this.reviewSignature();
    this.reviewKind = kind;
  }

  openSelectionReview(): void { this.startReview('selection'); }
  openBatchReview(): void { this.startReview('batch'); }
  openQuickReview(url: string): void {
    const picture: PictureItem = this.prepareQuickImage(url);
    this.reviewUrl = picture.url;
    this.reviewPictureName = picture.name;
    this.reviewAllowCompleted = this.downloadState(picture) === 'completed';
    this.startReview('quick');
  }
  openInspectedReview(): void {
    const picture: PictureItem | undefined = this.inspectedPicture;
    if (picture === undefined) { return; }
    this.reviewUrl = picture.url;
    this.reviewPictureName = picture.name;
    this.reviewAllowCompleted = this.downloadState(picture) === 'completed';
    this.startReview('inspected');
  }
  openPreviewSelectionReview(ids: string[]): void {
    this.reviewIds = ids.slice();
    this.startReview('previewSelection');
  }
  closeReview(): void { this.reviewGeneration++; this.reviewKind = ''; this.reviewPicking = false; }

  async pickReviewLocation(index: number): Promise<void> {
    if (index < 0 || index >= DOWNLOAD_LOCATIONS.size()) { return; }
    const location: string = DOWNLOAD_LOCATIONS.at(index).id;
    if (location !== 'custom') { this.reviewLocation = location; return; }
    if (!canIUse('SystemCapability.FileManagement.UserFileService.FolderSelection')) {
      this.reviewLocationRevision++;
      this.ui.say('本机不支持选择目录，仍使用' + this.reviewLocationLabel());
      return;
    }
    if (this.reviewPicking) { return; }
    const generation: number = this.reviewGeneration;
    this.reviewPicking = true;
    const choice: FolderChoice = await pickFolder(this.ui.context());
    if (generation !== this.reviewGeneration || this.reviewKind.length === 0) { return; }
    this.reviewPicking = false;
    this.reviewLocationRevision++;
    if (!choice.ok) {
      if (choice.message.length > 0) { this.ui.say(choice.message); }
      return;
    }
    this.reviewLocation = 'custom';
    this.reviewFolderUri = choice.uri;
    this.reviewFolderName = choice.name;
    if (choice.message.length > 0) { this.ui.say(choice.message); }
  }

  private reviewTarget(): DeliveryTarget {
    const target: DeliveryTarget = new DeliveryTarget();
    target.location = this.reviewLocation === 'custom' && this.reviewFolderUri.length === 0
      ? 'app' : this.reviewLocation;
    target.folderUri = this.reviewLocation === 'custom' ? this.reviewFolderUri : '';
    return target;
  }

  confirmReview(): void {
    const kind: string = this.reviewKind;
    if (kind.length === 0 || this.reviewPicking) { return; }
    if (kind === 'selection' && this.reviewSignature() !== this.reviewSignatureAtOpen) {
      this.reviewSignatureAtOpen = this.reviewSignature();
      this.reviewChanged = true;
      return;
    }
    const target: DeliveryTarget = this.reviewTarget();
    this.closeReview();
    if (kind === 'selection') { this.enqueue(target); }
    else if (kind === 'batch') { this.confirmBatchReview(target); }
    else if (kind === 'quick') { this.enqueueQuickImage(this.reviewUrl, target); }
    else if (kind === 'inspected') { this.downloadInspected(this.reviewAllowCompleted, target); }
    else if (kind === 'previewSelection') { this.downloadPreviewSelection(this.reviewIds, target); }
  }

  selectedLivePhotoCount(): number {
    return this.pictures.filter((item: PictureItem): boolean => item.selected && item.kind === 'livephoto').length;
  }

  destinationLabel(): string {
    return this.destinationText(DownloadStore.downloadLocation, DownloadStore.customDirName,
      this.mode === 'zip', this.selectedLivePhotoCount() > 0);
  }

  batchNamePreview(group: BatchPageGroup): string[] {
    return DownloadStore.previewNames(group.pictures, group.kind === 'direct' ? '' : group.pageUrl,
      group.title, this.batchReviewZip, this.nameMode, 2);
  }

  /** 稳定的预文件名摘要，供 BatchSourceCard 作为字符串参数接收。 */
  batchNameLine(group: BatchPageGroup): string {
    const names: string[] = this.batchNamePreview(group);
    if (names.length === 0) { return ''; }
    let text: string = '共 ' + group.pictures.length.toString() + ' 个文件 · 示例 ' + names.join('、');
    if (group.pictures.length > names.length) { text += '…'; }
    return text;
  }

  private presenceSource: DownloadItem[] | undefined = undefined;
  private presenceIndex: DownloadPresenceIndex = new DownloadPresenceIndex([]);

  syncDownloads(): void { this.downloadSnapshot = DownloadStore.downloads.slice(); }

  private downloadPresenceIndex(): DownloadPresenceIndex {
    if (this.presenceSource !== this.downloadSnapshot) {
      this.presenceSource = this.downloadSnapshot;
      this.presenceIndex = new DownloadPresenceIndex(this.downloadSnapshot);
    }
    return this.presenceIndex;
  }

  downloadState(item: PictureItem): DownloadPresence {
    return this.downloadPresenceIndex().presence(item.url, item.kind,
      (path: string): boolean => DownloadStore.exists(path));
  }

  eligibleSelectedCount(): number {
    return DownloadAdmission.plan(this.pictures, this.downloadSnapshot,
      (path: string): boolean => DownloadStore.exists(path)).result.added;
  }

  /** 已选但会被跳过的图片（已下载 / 任务进行中 / 本次选择里重复）。 */
  skippedSelected(): PictureItem[] {
    const seen: Set<string> = new Set<string>();
    const skipped: PictureItem[] = [];
    for (const picture of this.pictures) {
      if (!picture.selected || picture.url.length === 0) { continue; }
      const key: string = picture.kind + '\u0000' + picture.url;
      if (seen.has(key)) { continue; }
      seen.add(key);
      if (this.downloadState(picture) !== 'new') { skipped.push(picture); }
    }
    return skipped;
  }

  /** 确认页里被跳过项的名字摘要（最多列 3 个）。 */
  skippedSummary(): string {
    const skipped: PictureItem[] = this.skippedSelected();
    const names: string[] = [];
    for (let index: number = 0; index < skipped.length && index < 3; index++) {
      names.push(skipped[index].name);
    }
    return names.join('、') + (skipped.length > 3 ? '…' : '');
  }

  /** 从确认页直达已下载记录：跳到图库并按文件名定位。 */
  locateSkipped(): void {
    const skipped: PictureItem[] = this.skippedSelected();
    const completed: PictureItem | undefined = skipped.find((picture: PictureItem): boolean =>
      this.downloadState(picture) === 'completed');
    if (completed === undefined) {
      this.ui.say(skipped.length > 0 ? '跳过的图片正在下载任务中，可到任务页查看' : '没有可定位的重复图片');
      return;
    }
    const record: DownloadItem | undefined = this.downloadSnapshot.find((item: DownloadItem): boolean =>
      item.status === 'completed' && item.url === completed.url && item.kind === completed.kind
      && DownloadStore.exists(item.path));
    const name: string = record !== undefined ? record.name : completed.name;
    this.ui.focusLibrary(name.replace(new RegExp('\\.[^.]+$'), ''));
  }

  previewEligibleCount(ids: string[]): number {    const inScope: PictureItem[] = this.pictures.filter((item: PictureItem): boolean => ids.includes(item.uid));
    return DownloadAdmission.plan(inScope, this.downloadSnapshot,
      (path: string): boolean => DownloadStore.exists(path)).result.added;
  }

  recordDimensions(uid: string, url: string, width: number, height: number): void {
    PictureFactory.recordDimensions(this.pictures, uid, url, width, height);
    if (this.filterWidth.length > 0 || this.filterHeight.length > 0 || this.sortOrder === 'size') {
      this.updateFlowRows();
    }
  }

  clearFilters(): void {
    this.filterFormat = '';
    this.filterWidth = '';
    this.filterHeight = '';
    this.filterUrl = '';
    this.filterText = '';
    this.onlyNew = false;
    this.selectionOnly = false;
    this.quickFilter = '';
    this.sortOrder = 'page';
  }

  hasFilters(): boolean {
    return this.filterFormat.length > 0 || this.filterWidth.length > 0
      || this.filterHeight.length > 0 || this.filterUrl.trim().length > 0 || this.filterText.trim().length > 0
      || this.onlyNew || this.selectionOnly || this.quickFilter.length > 0 || this.sortOrder !== 'page';
  }

  @Computed
  get hiddenSelectedCount(): number {
    return this.selectedTotal - this.visiblePictures.filter((item: PictureItem): boolean => item.selected).length;
  }

  /** Clear narrowing conditions so every selected picture can be inspected before enqueue. */
  showSelected(): void {
    this.clearFilters();
    this.selectionOnly = true;
    this.scrollToTop();
  }
  /**
   * 选中的张数。头部「已选 N」、底部选择条、返回顶部按钮的落点都读它。
   *
   * 改成 `@Computed`：它纯粹是 `pictures` 里 `selected` 的数量，以前靠 `syncSelectedTotal()`
   * 在六处手动同步 —— 漏一处就是静默不刷新。
   *
   * 这里曾经有两条**真机踩出来**的 V1 结论，留作历史（V2 里两个坑都不存在了）：
   * 1. 改完选中态**不要重新赋值整个数组**：`this.pictures = this.pictures.slice()` 会把子组件
   *    `@ObjectLink` 的通知掐断，磁贴的 `@Watch` 一次都不响、蒙层根本不出现；
   * 2. 改选中态必须写「父组件自己数组里的那个引用」：从子组件回传上来的引用上写字段，
   *    值会变、计数也跟着变，但通知发不出去，磁贴的蒙层会「差一拍」。
   * V2 的 `@Trace` 按字段记录依赖、**不挑写的是哪个引用**，所以这两条自然消失。
   */
  @Computed
  get selectedTotal(): number {
    return this.selectedCount();
  }
  @Trace scanning: boolean = false;
  /** 'single' | 'zip' */
  @Trace mode: string = 'single';
  /** 这一页滚远了没有；返回顶部按钮据此出现。 */
  @Trace scrolled: boolean = false;

  attach(ui: UiPort): void {
    this.ui = ui;
    AuthenticatedPreview.clearStale(ui.context().cacheDir);
    const saved: BrowserData = BrowserCollection.load(ui.context());
    this.history = saved.history;
    this.bookmarks = saved.bookmarks;
    this.updateFlowRows();
  }

  isBookmarked(): boolean {
    return this.bookmarks.some((item: BrowserEntry): boolean => item.url === this.pageUrl);
  }

  toggleBookmark(): void {
    if (!BrowserCollection.validUrl(this.pageUrl)) { this.ui.say('请先打开网页'); return; }
    if (this.isBookmarked()) {
      this.bookmarks = this.bookmarks.filter((item: BrowserEntry): boolean => item.url !== this.pageUrl);
      this.ui.say('已取消收藏');
    } else {
      this.bookmarks = BrowserCollection.remember(this.bookmarks, this.pageUrl, this.pageTitle,
        Date.now(), 1000);
      this.ui.say('已加入收藏');
    }
    this.saveBrowserCollection();
  }

  removeBookmark(url: string): void {
    this.bookmarks = this.bookmarks.filter((item: BrowserEntry): boolean => item.url !== url);
    this.saveBrowserCollection();
  }

  removeHistory(url: string): void {
    this.history = this.history.filter((item: BrowserEntry): boolean => item.url !== url);
    this.saveBrowserCollection();
  }

  async copyBrowserUrl(url: string): Promise<void> {
    try {
      await Clipboard.writeText(url);
      this.ui.say('已复制网址');
    } catch (error) {
      this.ui.say('复制网址失败，请重试');
    }
  }

  clearHistory(): void {
    this.ui.confirm('清空浏览记录', '将删除本机的浏览记录，收藏不会受到影响。', '清空', (): void => {
      this.history = [];
      this.saveBrowserCollection();
    }, true);
  }

  private rememberPage(url: string, title: string): void {
    if (!BrowserCollection.validUrl(url)) { return; }
    this.history = BrowserCollection.remember(this.history, url, title, Date.now(),
      BrowserCollection.HISTORY_LIMIT);
    // 页面标题可能在跳转后才出现，同时更新已有收藏的标题。
    this.bookmarks = this.bookmarks.map((item: BrowserEntry): BrowserEntry => {
      if (item.url !== url || title.trim().length === 0) { return item; }
      const updated: BrowserEntry = new BrowserEntry();
      updated.url = item.url;
      updated.title = title;
      updated.visitedAt = item.visitedAt;
      return updated;
    });
    this.saveBrowserCollection();
  }

  private saveBrowserCollection(): void {
    const data: BrowserData = new BrowserData();
    data.history = this.history;
    data.bookmarks = this.bookmarks;
    if (!BrowserCollection.save(this.ui.context(), data)) {
      this.ui.say('浏览记录或收藏保存失败，请检查设备存储空间');
    }
  }

  /** 交给 `Web({ controller })`；控制器必须自始至终是同一个实例。 */
  browserController(): webview.WebviewController {
    return this.browser;
  }

  /** Update the embedded browser identity and reload the current page with the new value. */
  applyBrowserUserAgent(): void {
    const current: string = this.pageUrl;
    try {
      this.browser.setCustomUserAgent(WebIdentity.selectedUserAgent());
      if (current.startsWith('http://') || current.startsWith('https://')) {
        this.browser.loadUrl(current);
      }
    } catch (error) {
      // If the Web component is not attached yet, the next explicit navigation applies it.
    }
  }

  browserPageEnded(quality: string): void {
    const firstBlank: boolean = !this.initialPageFinished
      && this.pendingBrowserUrl.length === 0 && this.pageUrl.length === 0;
    this.initialPageFinished = true;
    if (firstBlank) { this.scanning = false; return; }
    try {
      SiteSession.rememberAuthenticated(this.browser.getUrl(), Date.now());
    } catch (error) {}
    // 登录流程可能在网页加载结束时刚写入 Cookie；保存一次，减少短时间退出时丢会话的窗口。
    SiteSession.flushCookies();
    if (this.directLinkActive) { return; }
    if (this.browserProblem.length > 0) { return; }
    if (this.pendingBrowserUrl.length === 0) {
      this.scan(quality, this.needsQualityRescan(quality));
      return;
    }
    const url: string = this.pendingBrowserUrl;
    this.pendingBrowserUrl = '';
    try {
      this.browser.setCustomUserAgent(WebIdentity.selectedUserAgent());
      this.browser.loadUrl(url);
    } catch (error) {
      this.scanning = false;
      this.ui.say('无法打开该链接：' + String(error));
    }
  }

  /** 交给 `Scroll(scroller)`。 */
  cancelScrollRestore(): void { this.anchor.cancel(); }

  scrollController(): Scroller {
    return this.scroller;
  }

  // ------------------------------------------------------------------ 返回顶部

  /**
   * 记下这一页滚远了没有。
   *
   * **不要读 `onDidScroll` 回调给的那两个 offset**：它们不是「当前总偏移」，而是这一帧的增量
   * （真机实测一次滑动里回调出 0.37 / 0.36 / 0.33… 这种小数值，直接拿去比阈值永远是 false，
   * 按钮就永远不出现）。总偏移只能从 Scroller 上取。
   */
  markScrolled(): void {
    this.scrolled = this.scroller.currentOffset().yOffset > ScreenMetrics.scrollThreshold();
  }

  scrollToTop(): void {
    this.scroller.scrollTo({
      xOffset: 0,
      yOffset: 0,
      animation: { duration: 320, curve: Curve.FastOutSlowIn }
    });
  }

  resumeBrowser(): void {
    this.directLinkActive = false;
    this.ui.showBrowser();
  }

  // ------------------------------------------------------------------ 浏览

  /**
   * 把剪贴板里的链接填进地址栏，并直接打开——这一步和用户在地址栏里
   * 手输/回车完全等价，所以复用 `visit()`，不再单独写一套加载逻辑。
   */
  async pasteAddress(): Promise<void> {
    let text: string = '';
    try {
      text = await Clipboard.readText();
    } catch (error) {
      this.ui.say(Clipboard.readProblemMessage(error));
      return;
    }
    const link: string = text.trim();
    if (link.length === 0) {
      this.ui.say('剪贴板为空');
      return;
    }
    this.address = link;
    this.visit();
  }

  pasteAuthorizationFailed(code: number): void {
    console.error('paste button authorization failed, code=' + code.toString());
    this.ui.say('无法获取剪贴板临时授权，请重试或手动输入');
  }

  /** 文本变化会作废在途探测；已经缓存的确定结论仍按 URL 复用。 */
  setBatchText(value: string): void {
    this.cancelBatchPages(); this.batchGroups = [];
    this.batchText = value;
    this.batchStage = 'edit';
    this.batchReview = new BatchLinkReport();
    this.batchReviewZip = false;
    this.cancelBatchProbe();
    this.batchProbeNote = '';
  }

  async startBatchCheck(): Promise<void> {
    if (this.batchProbing) { return; }
    const pending: string[] = this.batchReport.rows
      .filter((row: BatchLinkRow): boolean => row.status === BatchLinkStatus.PENDING)
      .map((row: BatchLinkRow): string => row.url);
    if (pending.length === 0) {
      this.ui.say('没有待确认的链接');
      return;
    }
    await this.runBatchProbe(pending);
  }

  /**
   * 进入二次确认前按需探测待确认链接。
   *
   * 这里只准备 review 快照，不入队；真正的入队由用户再点一次完成。
   */
  async reviewBatch(): Promise<void> {
    if (this.batchProbing || this.batchResolving) { return; }
    const zipMode: boolean = this.mode === 'zip';
    let report: BatchLinkReport = this.batchReport;
    if (report.urls.length === 0) {
      this.ui.say('没有可导入的图片或网页链接');
      return;
    }
    const pending: string[] = report.rows
      .filter((row: BatchLinkRow): boolean => row.status === BatchLinkStatus.PENDING)
      .map((row: BatchLinkRow): string => row.url);
    if (pending.length > 0) {
      const completed: boolean = await this.runBatchProbe(pending);
      if (!completed) { return; }
      report = this.batchReport;
    }
    if (report.urls.length === 0) {
      this.ui.say('没有可导入的图片直链');
      return;
    }
    this.batchReview = BatchLinks.merge(BatchLinks.parse(this.batchText), this.batchChecks);
    this.batchReviewZip = zipMode;
    this.batchGroups = BatchPageGroups.create(this.batchReview);
    this.batchStage = 'review';
    await this.resolveBatchPages(this.batchGroups);
  }

  /** 用户不想等探测时保留未确认项直接进入 review；在途请求最多再等一个超时。 */
  skipBatchProbe(): void {
    if (!this.batchProbing) { return; }
    if (this.batchToken !== undefined) { this.batchToken.cancel(); }
    this.batchProbeNote = '已跳过检查，未确认链接仍会导入';
  }

  cancelBatchReview(): void {
    this.cancelBatchPages(); this.batchGroups = [];
    this.batchStage = 'edit';
    this.batchReview = new BatchLinkReport();
    this.batchReviewZip = false;
  }

  /** 二次确认后入队；使用 review 时的模式快照，避免确认期间切换模式造成不一致。 */
  confirmBatchReview(destination?: DeliveryTarget): void {
    if (this.batchResolving || this.batchHandling || this.batchStage !== 'review') { return; }
    const jobs: BatchPageDownload[] = BatchPageGroups.downloads(this.batchGroups);
    const count: number = this.batchSelectedCount;
    if (count === 0) {
      this.ui.say('没有可导入的图片直链');
      return;
    }
    let added: number = 0;
    let skipped: number = 0;
    for (const job of jobs) {
      const result: AdmissionResult = DownloadStore.add(job.pictures, job.pageUrl, job.title,
        this.batchReviewZip, false, this.nameMode, destination);
      added += result.added;
      skipped += result.skipped();
    }
    if (added === 0) {
      this.ui.say('所选图片已下载或正在下载，没有新增任务');
      return;
    }
    this.cancelBatchPages(); this.batchGroups = [];
    this.batchText = '';
    this.batchChecks = [];
    this.batchStage = 'edit';
    this.batchReview = new BatchLinkReport();
    this.batchReviewZip = false;
    this.batchProbeNote = '';
    this.ui.switchTab(TAB_TASKS);
    this.ui.say('已加入 ' + added.toString() + ' 张图片'
      + (skipped > 0 ? '，跳过 ' + skipped.toString() + ' 张重复图片' : ''));
  }

  private cancelBatchProbe(): void {
    this.batchProbeGeneration++;
    if (this.batchToken !== undefined) {
      this.batchToken.cancel();
      this.batchToken = undefined;
    }
    this.batchProbing = false;
    this.batchProbeDone = 0;
    this.batchProbeTotal = 0;
  }

  private async runBatchProbe(urls: string[]): Promise<boolean> {
    if (urls.length === 0) { return true; }
    this.batchProbeGeneration++;
    const generation: number = this.batchProbeGeneration;
    const token: BatchProbeToken = new BatchProbeToken();
    this.batchToken = token;
    this.batchProbing = true;
    this.batchProbeDone = 0;
    this.batchProbeTotal = urls.length;
    this.batchProbeNote = '';
    try {
      const checks: BatchLinkCheck[] = await BatchLinkProbe.check(urls, token,
        (done: number, total: number): void => {
          if (generation !== this.batchProbeGeneration) { return; }
          this.batchProbeDone = done;
          this.batchProbeTotal = total;
        });
      if (generation !== this.batchProbeGeneration) { return false; }
      this.batchChecks = this.batchChecks.concat(checks);
      this.batchProbeNote = this.probeNoteOf(checks, urls.length);
      return true;
    } finally {
      if (generation === this.batchProbeGeneration) {
        this.batchProbing = false;
        this.batchToken = undefined;
      }
    }
  }

  private probeNoteOf(checks: BatchLinkCheck[], requested: number): string {
    let image: number = 0;
    let page: number = 0;
    let unknown: number = 0;
    for (const check of checks) {
      if (check.kind === BatchCheckKind.IMAGE) {
        image++;
      } else if (check.kind === BatchCheckKind.PAGE) {
        page++;
      } else {
        unknown++;
      }
    }
    let text: string = '已检查 ' + checks.length.toString() + ' 条';
    const details: string[] = [];
    if (image > 0) { details.push('确认图片 ' + image.toString()); }
    if (page > 0) { details.push('待解析网页 ' + page.toString()); }
    if (unknown > 0) { details.push('仍待确认 ' + unknown.toString()); }
    if (details.length > 0) { text += '：' + details.join('，'); }
    const missed: number = requested - checks.length;
    if (missed > 0) { text += ' · ' + missed.toString() + ' 条未检查，仍可导入'; }
    return text;
  }

  /** 预览页把当前浏览顺序同步过来，用于预取相邻张。 */
  setPreviewOrder(ids: string[]): void { this.previewOrder = ids.slice(); }

  /**
   * 预取上一张 / 下一张网页原图。
   *
   * 只在**当前张加载完成之后**串行发起：`AuthenticatedPreview.load()` 开头会
   * `cancelRequest()`，并发预取会把当前这张也取消掉。结果进入同一个会话缓存（最多 5 张），
   * 用户滑到相邻张时 `inspect()` 直接命中缓存。
   */
  private prefetchAround(uid: string): void {
    this.prefetchGeneration++;
    const index: number = this.previewOrder.indexOf(uid);
    if (index < 0) { return; }
    const queue: string[] = [];
    if (index + 1 < this.previewOrder.length) { queue.push(this.previewOrder[index + 1]); }
    if (index - 1 >= 0) { queue.push(this.previewOrder[index - 1]); }
    this.prefetchQueue = queue;
    this.runPrefetch();
  }

  private runPrefetch(): void {
    if (this.prefetching) { return; }
    const uid: string | undefined = this.prefetchQueue.shift();
    if (uid === undefined) { return; }
    const picture: PictureItem | undefined = this.pictures.find((item: PictureItem): boolean => item.uid === uid);
    if (picture === undefined || (picture.kind === 'livephoto' && picture.motionUrl.length === 0)
      || LocalPreview.find(picture.url, picture.kind, this.downloadSnapshot) !== undefined) {
      this.runPrefetch();
      return;
    }
    const generation: number = this.prefetchGeneration;
    this.prefetching = true;
    this.preview.load(picture.url, this.pageUrl, this.ui.context().cacheDir, false)
      .then((result: PreviewResult): void => {
        if (generation !== this.prefetchGeneration) { return; }
        if (result.width > 0 && result.height > 0) {
          picture.width = result.width;
          picture.height = result.height;
        }
      })
      .catch((): void => {})
      .finally((): void => {
        this.prefetching = false;
        if (generation === this.prefetchGeneration) { this.runPrefetch(); }
      });
  }

  inspect(uid: string, force: boolean = false): void {
    const picture: PictureItem | undefined = this.pictures.find((item: PictureItem): boolean => item.uid === uid);
    if (picture === undefined) { return; }
    this.closeInspection(true);
    const generation: number = this.inspectionGeneration;
    this.inspectedUid = uid;
    this.previewDownloadQueued = DownloadStore.downloads.some((item): boolean => item.url === picture.url
      && item.kind === picture.kind && ['queued', 'waiting', 'running', 'paused', 'starting'].includes(item.status));
    this.inspectionBytes = 0;
    this.inspectionLoading = true;
    const url: string = picture.url;
    const local: LocalPreviewFile | undefined = LocalPreview.find(url, picture.kind, DownloadStore.downloads);
    if (local !== undefined) {
      const displayPath: string = picture.kind === 'livephoto' ? local.stillPath : local.path;
      let uri: string = '';
      try {
        if (displayPath.length > 0) { uri = fileUri.getUriFromPath(displayPath); }
      } catch (error) {}
      if (uri.length > 0) {
        this.inspectionBytes = local.size;
        this.inspectionLoading = false;
        this.previewUri = uri;
        this.previewFromLocal = true;
        this.previewLocalPath = displayPath;
        this.previewMotionPath = local.motionPath;
        this.previewLocalAnimated = local.animated;
        this.previewMessage = picture.kind === 'livephoto'
          ? local.motionPath.length > 0 ? '本地实况照片 · 点击画面可重播' : '本地实况封面'
          : local.animated ? '本地原图 · 动图播放' : '本地原图 · 放大可查看更清晰细节';
        this.prefetchAround(uid);
        return;
      }
    }
    if (picture.kind === 'image' || (picture.kind === 'livephoto' && picture.motionUrl.length > 0)) {
      this.previewLoading = true;
      this.previewPhase = 'connecting';
      this.previewMessage = '正在加载预览…';
      this.preview.load(url, this.pageUrl, this.ui.context().cacheDir, force,
        (progress: PreviewLoadProgress): void => {
          if (generation !== this.inspectionGeneration) { return; }
          this.previewPhase = progress.phase;
          this.previewReceived = progress.received;
          this.previewTotal = progress.total;
        }).then((result: PreviewResult): void => {
        if (generation !== this.inspectionGeneration) { return; }
        this.previewUri = result.uri;
        this.previewLocalPath = result.path;
        this.previewMotionPath = '';
        this.previewFailure = result.failure;
        this.previewLocalAnimated = result.animated;
        if (result.width > 0 && result.height > 0) {
          picture.width = result.width;
          picture.height = result.height;
        }
        this.previewMessage = picture.kind === 'livephoto' && result.uri.length > 0
          ? result.animated ? '实况预览 · 可暂停或保存当前帧'
            : '实况静图预览 · 下载后可播放动态部分'
          : result.animated && result.path.length > 0 ? '动图预览 · 可暂停或保存当前帧' : result.message;
        this.previewLoading = false;
        this.previewPhase = result.uri.length > 0 ? 'ready' : 'failed';
        if (result.uri.length > 0) { this.prefetchAround(uid); }
      }).catch((): void => {
        if (generation !== this.inspectionGeneration) { return; }
        this.previewLoading = false;
        this.previewPhase = 'failed';
        this.previewFailure = 'network';
        this.previewMessage = '预览不可用，可查看来源页或下载原文件';
      });
    } else {
      this.previewMessage = local !== undefined ? '本地实况文件缺少可用封面，可重新下载'
        : '实况照片包下载后可预览';
    }
    SizeArbiter.measure(url, this.pageUrl).then((bytes: number): void => {
      if (generation !== this.inspectionGeneration || this.inspectedPicture?.url !== url) { return; }
      this.inspectionBytes = bytes;
      this.inspectionLoading = false;
    }).catch((): void => {
      if (generation === this.inspectionGeneration) { this.inspectionLoading = false; }
    });
  }

  suspendInspection(): void {
    this.inspectionGeneration++;
    this.preview.cancelRequest();
    this.previewLoading = false;
    this.inspectionLoading = false;
  }

  cancelPreviewLoading(): void {
    if (!this.previewLoading) { return; }
    this.suspendInspection();
    this.previewPhase = 'cancelled';
    this.previewFailure = 'cancelled';
    this.previewMessage = '加载已取消，可重试或下载后查看';
  }

  closeInspection(preserveCache: boolean = false): void {
    this.inspectionGeneration++;
    this.prefetchGeneration++;
    this.prefetchQueue = [];
    this.inspectedUid = '';
    this.previewUri = '';
    this.previewFailure = '';
    this.previewDownloadQueued = false;
    this.previewMessage = '';
    this.previewLoading = false;
    this.previewPhase = 'idle';
    this.previewReceived = 0;
    this.previewTotal = 0;
    this.previewFromLocal = false;
    this.previewLocalPath = '';
    this.previewMotionPath = '';
    this.previewLocalAnimated = false;
    if (preserveCache) { this.preview.cancelRequest(); } else { this.preview.cancel(); }
  }

  /** A completed download replaces the preview source without changing image identity. */
  refreshLocalPreview(): void {
    const picture: PictureItem | undefined = this.inspectedPicture;
    if (picture === undefined) { return; }
    this.previewDownloadQueued = DownloadStore.downloads.some((item): boolean => item.url === picture.url
      && item.kind === picture.kind && ['queued', 'waiting', 'running', 'paused', 'starting'].includes(item.status));
    const local: LocalPreviewFile | undefined = LocalPreview.find(picture.url, picture.kind, DownloadStore.downloads);
    if (local === undefined) {
      if (this.previewFromLocal) { this.inspect(picture.uid); }
      return;
    }
    const path: string = picture.kind === 'livephoto' ? local.stillPath : local.path;
    if (path.length === 0) {
      if (this.previewFromLocal) { this.inspect(picture.uid); }
      return;
    }
    if (this.previewFromLocal && this.previewLocalPath === path
      && this.previewMotionPath === local.motionPath) { return; }
    let uri: string = '';
    try { if (path.length > 0) { uri = fileUri.getUriFromPath(path); } } catch (error) { return; }
    if (uri.length === 0) { return; }
    this.inspectionGeneration++;
    this.preview.cancelRequest();
    this.previewUri = uri;
    this.previewLocalPath = path;
    this.previewMotionPath = local.motionPath;
    this.previewLocalAnimated = local.animated;
    this.previewFromLocal = true;
    this.previewLoading = false;
    this.previewFailure = '';
    this.inspectionBytes = local.size;
    this.inspectionLoading = false;
    this.previewMessage = picture.kind === 'livephoto' ? local.motionPath.length > 0
      ? '本地实况照片 · 点击画面可重播' : '本地实况封面'
      : local.animated ? '本地原图 · 动图播放' : '本地原图 · 放大可查看更清晰细节';
  }

  /** Download this preview's selected range while keeping the overlay and selection intact. */
  downloadPreviewSelection(ids: string[], destination?: DeliveryTarget): void {
    const copies: PictureItem[] = [];
    for (const id of ids) {
      const picture: PictureItem | undefined = this.pictures.find((item: PictureItem): boolean => item.uid === id);
      if (picture === undefined || !picture.selected) { continue; }
      const copy: PictureItem = PictureFactory.fromUrl(picture.url);
      copy.name = picture.name;
      copy.kind = picture.kind;
      copy.motionUrl = picture.motionUrl;
      copy.userNamed = picture.userNamed;
      copy.description = picture.description;
      copies.push(copy);
    }
    if (copies.length === 0) {
      this.ui.say('请先选择图片');
      return;
    }
    const result: AdmissionResult = DownloadStore.add(copies, this.pageUrl, this.pageTitle,
      this.mode === 'zip', false, this.nameMode, destination);
    if (result.added === 0) {
      this.ui.say('所选图片已下载或正在下载，没有新增任务');
      return;
    }
    this.refreshLocalPreview();
    this.ui.say('已加入 ' + result.added.toString() + ' 张图片'
      + (this.mode === 'zip' ? '，普通图片将打包为 ZIP' : '')
      + (result.skipped() > 0 ? '；已跳过 ' + result.skipped().toString() + ' 张重复图片' : ''));
  }

  /** Explicit single-image recovery action; leave the grid selection and ZIP setting untouched. */
  downloadInspected(allowCompleted: boolean = false, destination?: DeliveryTarget): void {
    const picture: PictureItem | undefined = this.inspectedPicture;
    if (picture === undefined) { return; }
    if (destination !== undefined && picture.url !== this.reviewUrl) {
      this.ui.say('当前预览图片已变化，请重新确认下载');
      return;
    }
    const copy: PictureItem = PictureFactory.fromUrl(picture.url);
    copy.name = picture.name;
    copy.kind = picture.kind;
    copy.motionUrl = picture.motionUrl;
    copy.userNamed = picture.userNamed;
    copy.description = picture.description;
    const result: AdmissionResult = DownloadStore.add([copy], this.pageUrl, this.pageTitle,
      false, allowCompleted, this.nameMode, destination);
    this.previewDownloadQueued = result.added > 0 || result.skippedActive > 0;
    this.ui.say(result.added > 0 ? '已加入下载任务，完成后可在图库查看'
      : result.skippedActive > 0 ? '这张图片已在下载任务中' : '这张图片已下载，可选择重新下载');
  }

  requestInspectedDownload(): void {
    this.openInspectedReview();
  }

  /** Resolve a long-pressed Web image without changing the user's grid selection. */
  prepareQuickImage(sourceUrl: string): PictureItem {
    if (!this.pageUrl.startsWith('http')) {
      try {
        const current: string = this.browser.getUrl();
        if (current.startsWith('https://') || current.startsWith('http://')) { this.pageUrl = current; }
      } catch (error) {}
    }
    const match: PictureItem | undefined = this.pictures.find((item: PictureItem): boolean =>
      item.sourceUrl === sourceUrl || item.elementUrl === sourceUrl || item.url === sourceUrl);
    if (match !== undefined) { return match; }
    const picture: PictureItem = PictureFactory.fromUrl(sourceUrl);
    picture.selected = false;
    this.pictures = this.pictures.concat([picture]);
    this.ui.say('网页图片尚未匹配到扫描原图，将使用当前图片地址');
    return picture;
  }

  downloadQuickImage(sourceUrl: string): void {
    this.openQuickReview(sourceUrl);
  }

  private enqueueQuickImage(sourceUrl: string, destination: DeliveryTarget): void {
    const picture: PictureItem | undefined = this.pictures.find((item: PictureItem): boolean => item.url === sourceUrl);
    if (picture === undefined) { this.ui.say('图片已变化，请重新选择'); return; }
    const enqueue: (allowCompleted: boolean) => void = (allowCompleted: boolean): void => {
      const copy: PictureItem = PictureFactory.fromUrl(picture.url);
      copy.name = picture.name;
      copy.kind = picture.kind;
      copy.motionUrl = picture.motionUrl;
      copy.userNamed = picture.userNamed;
      const result: AdmissionResult = DownloadStore.add([copy], this.pageUrl, this.pageTitle,
        false, allowCompleted, this.nameMode, destination);
      this.ui.say(result.added > 0 ? '已加入下载任务，完成后可在图库查看'
        : result.skippedActive > 0 ? '这张图片已在下载任务中' : '这张图片已下载');
    };
    enqueue(this.reviewAllowCompleted);
  }

  inspectionSizeLabel(): string {
    return this.inspectionLoading ? '查询中…'
      : (this.inspectionBytes > 0 ? formatBytes(this.inspectionBytes) + '（已测得）' : '未知');
  }

  /**
   * 打开地址栏里的链接。
   *
   * 三档判断只看 `MediaFormat.mediaKindOf`（扩展名白名单与命名共用一份）：
   * 实况照片包（`.livp` / `.livephoto`）和图片直链都直接建成一张选中的卡片，
   * 其余交给内嵌浏览器扫描 —— 原来这里写死了一条正则，`.livp`、`.bmp`、`.heif`
   * 这些地址都会被当成网页去 load，用户看到的是浏览器解析不了的二进制。
   */
  visit(): void {
    let input: string = this.address.trim();
    if (input.length === 0) {
      return;
    }
    this.stopExpansion(false);
    this.expansionMessage = '';
    // 打开新链接要立刻作废排队中的重扫与在飞结果，否则上一页的结果会落到新页面上。
    this.scanner.invalidate();
    this.loginWall = false;
    if (!input.startsWith('http://') && !input.startsWith('https://')) {
      input = 'https://' + input;
    }
    this.address = input;
    this.pageUrl = input;
    this.selectionOnly = false;
    this.pictures = [];
    this.closeInspection();
    this.pendingBrowserUrl = '';
    const kind: string = MediaFormat.mediaKindOf(input);
    if (kind === 'livephoto') {
      this.directLinkActive = true;
      this.scanning = false;
      this.ui.showResults();
      this.pictures = [PictureFactory.fromUrl(input)];
      this.pageTitle = '实况照片';
      this.ui.say('这是一个实况照片包，下载后可在应用内播放');
      this.rememberPage(input, this.pageTitle);
      return;
    }
    if (kind === 'image') {
      this.directLinkActive = true;
      this.scanning = false;
      this.ui.showResults();
      this.pictures = [PictureFactory.fromUrl(input)];
      this.pageTitle = '图片';
      this.ui.say('这是一个图片地址');
      this.rememberPage(input, this.pageTitle);
      return;
    }
    this.pageTitle = '';
    this.directLinkActive = false;
    this.browserProblem = '';
    this.scanning = true;
    this.ui.showBrowser();
    if (!this.initialPageFinished) {
      this.pendingBrowserUrl = input;
      return;
    }
    try {
      this.browser.setCustomUserAgent(WebIdentity.selectedUserAgent());
      this.browser.loadUrl(input);
    } catch (error) {
      this.scanning = false;
      this.ui.say('无法打开该链接：' + String(error));
    }
  }

  navigateBack(): void {
    try {
      if (this.browser.accessBackward()) { this.browser.backward(); }
    } catch (error) { this.ui.say('无法返回上一页'); }
  }

  navigateForward(): void {
    try {
      if (this.browser.accessForward()) { this.browser.forward(); }
    } catch (error) { this.ui.say('无法前进到下一页'); }
  }

  reload(): void {
    try {
      this.browserProblem = '';
      this.browser.refresh();
    } catch (error) { this.ui.say('无法重新加载网页'); }
  }

  navigationStarted(): void {
    if (this.directLinkActive) { return; }
    this.stopExpansion(false);
    this.expansionMessage = '';
    this.scanner.invalidate();
    this.scanning = true;
    this.browserProblem = '';
    this.loginWall = false;
    this.pageUrl = '';
    this.pageTitle = '';
    this.selectionOnly = false;
    this.pictures = [];
    this.closeInspection();
  }

  navigationFailed(message: string): void {
    if (this.directLinkActive) { return; }
    this.stopExpansion(false);
    this.scanner.invalidate();
    this.scanning = false;
    this.browserProblem = message.length > 0 ? message : '网页加载失败，请检查链接或网络后重试';
  }

  /**
   * 扫描浏览器当前页面的图片。
   *
   * `quality` 由调用方从设置里取（DiscoverScreen 直接读 SettingsViewModel）——
   * 扫描器只认档位 id，不认「谁存的档位」。
   */
  scan(quality: string, replaceResults: boolean = false): void {
    this.stopExpansion(false);
    this.scanning = true;
    const selectedUrls: Set<string> = new Set<string>();
    if (replaceResults) {
      for (const item of this.pictures) { if (item.selected) { selectedUrls.add(item.url); } }
    }
    let fresh: PictureItem[] = [];
    let freshUrl: string = this.pageUrl;
    let freshTitle: string = this.pageTitle;
    const events: ScanEvents = {
      onProgress: (data: ScanData): void => {
        this.loginWall = data.loginWall === true;
        if (this.loginWall) { SiteSession.remember(data.url, Date.now()); }
        SiteSession.rememberAuthenticated(data.url, Date.now());
        if (replaceResults) {
          freshUrl = data.url || freshUrl;
          freshTitle = data.title || freshTitle;
          fresh = PictureFactory.merge(fresh, data.images);
          return;
        }
        if (data.url !== this.pageUrl) {
          this.selectionOnly = false;
          this.pictures = [];
          this.closeInspection();
        }
        this.pageUrl = data.url;
        this.address = data.url;
        this.pageTitle = data.title;
        if (data.url !== this.history[0]?.url || data.title !== this.history[0]?.title) {
          this.rememberPage(data.url, data.title);
        }
        this.pictures = PictureFactory.merge(this.pictures, data.images);
        // 扫描是「按 url 合并」的：上一轮选中的图会被复用，计数要跟着重算。
        },
      onSettled: (total: number): void => {
        this.scanning = false;
        if (replaceResults) {
          if (fresh.length === 0) {
            this.ui.say('重新扫描未找到图片，已保留原结果，可重试');
            return;
          }
          let kept: number = 0;
          for (const item of fresh) {
            item.selected = selectedUrls.has(item.url);
            if (item.selected) { kept++; }
          }
          this.rescanLostSelection = selectedUrls.size - kept;
          this.pageUrl = freshUrl;
          this.address = freshUrl;
          this.pageTitle = freshTitle;
          if (freshUrl !== this.history[0]?.url || freshTitle !== this.history[0]?.title) {
            this.rememberPage(freshUrl, freshTitle);
          }
          this.pictures = fresh;
          this.selectionOnly = false;
          this.closeInspection();
          if (this.rescanLostSelection > 0) {
            this.ui.say('已应用取图方式，' + this.rescanLostSelection.toString() + ' 张原选择不在新结果中');
          }
        }
        this.scannedQuality = quality;
        if (total === 0 && !replaceResults) {
          if (!this.loginWall) { this.ui.say('暂未扫描到图片，滚动页面后点刷新可再试'); }
        }
      },
      onAborted: (): void => {
        this.scanning = false;
        this.loginWall = false;
      },
      onError: (message: string): void => {
        this.scanning = false;
        this.loginWall = false;
        this.ui.say(message);
      }
    };
    this.scanner.start(this.browser, quality, events, this.address);
  }

  /** 登录 / 验证完成后重新检查当前页；保留已有结果，按 URL 合并。 */
  rescanAfterLogin(quality: string): void {
    this.loginWall = false;
    this.scanner.invalidate();
    this.scan(quality, false);
  }

  needsQualityRescan(quality: string): boolean {
    return !this.directLinkActive && this.pageUrl.startsWith('http') && this.pictures.length > 0
      && this.scannedQuality.length > 0 && this.scannedQuality !== quality;
  }

  /** 页面销毁 / 换页时停掉排队中的重扫（页面没了还继续注入脚本是白跑）。 */
  cancelScan(preserveInspection: boolean = false): void {
    this.cancelScrollRestore();
    if (this.batchResolving || this.batchHandling) { this.cancelBatchPages(); }
    this.scanner.invalidate();
    this.scanning = false;
    if (preserveInspection) { this.suspendInspection(); } else { this.closeInspection(); }
    this.stopExpansion();
  }

  canExpand(): boolean {
    return !this.directLinkActive && this.pageUrl.startsWith('http')
      && !this.scanning && this.browserProblem.length === 0;
  }

  stopExpansion(announce: boolean = true): void {
    const wasRunning: boolean = this.expanding;
    this.expansion.stop();
    this.expansionGeneration++;
    this.expanding = false;
    if (wasRunning && announce) {
      this.expansionMessage = '已停止，本次新增 ' + this.expansionAdded.toString() + ' 张';
    }
  }

  loadMore(quality: string): void {
    if (this.expanding || !this.canExpand()) { return; }
    this.scanner.invalidate();
    this.closeInspection();
    this.stopExpansion(false);
    const generation: number = this.expansionGeneration;
    const url: string = this.pageUrl;
    this.expanding = true;
    this.expansionAdded = 0;
    this.expansionMessage = '正在加载，本次新增 0 张';
    this.ui.showBrowser();
    this.expansion.run(url, this.pictures.map((item: PictureItem): string => item.url),
      async (): Promise<ExpansionStep> => {
        const order: string[] = ScanStrategies.of(quality).order();
        const upgrade: boolean = ScanStrategies.of(quality).arbitrate();
        // 先采集上次滚动触发的图片，再滚动一屏；不点击链接、不切换网页。
        const raw: webview.JsMessageExt = await this.browser.runJavaScriptExt(ScanProtocol.script(order, upgrade));
        if (generation !== this.expansionGeneration) { throw new Error('cancelled'); }
        const data: ScanData = ScanProtocol.parse(raw.getString());
        if (data.url !== url) { throw new Error('page changed'); }
        // 「加载更多」同样要把微博实况照片的动态部分补上（结果按 bid 缓存，不会每轮都请求）。
        await WeiboLivePhotos.apply(data.url, data.images);
        if (generation !== this.expansionGeneration) { throw new Error('cancelled'); }
        if (upgrade) {
          await ScanUpgrader.apply(data.images, data.url, (): boolean => generation === this.expansionGeneration);
        }
        if (generation !== this.expansionGeneration) { throw new Error('cancelled'); }
        const scroll: webview.JsMessageExt = await this.browser.runJavaScriptExt(
          '(() => { if (location.href !== ' + JSON.stringify(url) + ') return false;'
          + ' const root = document.scrollingElement || document.documentElement;'
          + ' let target = root; let maxScroll = Math.max(0, root.scrollHeight - root.clientHeight);'
          + ' if (maxScroll <= 2) {'
          + '   const nodes = document.querySelectorAll("*"); let largest = 0;'
          + '   for (let i = 0; i < nodes.length; i++) {'
          + '     const node = nodes[i]; const style = window.getComputedStyle(node);'
          + '     if (style.overflowY !== "auto" && style.overflowY !== "scroll") continue;'
          + '     const rect = node.getBoundingClientRect();'
          + '     if (rect.width <= 0 || rect.height <= 0 || rect.bottom <= 0 || rect.top >= window.innerHeight) continue;'
          + '     const extent = node.scrollHeight - node.clientHeight;'
          + '     if (extent > largest + 2) { target = node; largest = extent; }'
          + '   }'
          + '   maxScroll = Math.max(0, target.scrollHeight - target.clientHeight);'
          + ' }'
          + ' const delta = Math.max(200, Math.floor((target.clientHeight || window.innerHeight) * 0.8));'
          + ' if (maxScroll > 2) target.scrollTop = Math.min(maxScroll, target.scrollTop + delta);'
          + ' else window.scrollBy(0, delta);'
          + ' return maxScroll <= 2 || target.scrollTop >= maxScroll - 2; })()');
        return { data: data, bottom: scroll.getBoolean() };
      },
      (data: ScanData, added: number): void => {
        this.pictures = PictureFactory.merge(this.pictures, data.images);
        this.expansionAdded = added;
        this.expansionMessage = '正在加载，本次新增 ' + added.toString() + ' 张';
      },
      (added: number, limited: boolean): void => {
        this.expanding = false;
        this.expansionMessage = '本次新增 ' + added.toString() + ' 张'
          + (limited ? '，可再次加载更多' : '，当前页暂未发现更多图片');
        this.ui.say(this.expansionMessage);
      },
      (): void => {
        this.expanding = false;
        this.expansionMessage = '加载已停止，已找到的图片仍保留，可重试或手动浏览';
      });
  }

  // ------------------------------------------------------------------ 选择

  private selectedCount(): number {
    return this.pictures.filter((item: PictureItem): boolean => item.selected).length;
  }

  /**
   * 切换一张图的选中态。
   *
   * 参数是 **uid 而不是 `PictureItem`**：这条在 V1 下是必须的 —— 从子组件回传上来的引用上
   * 写字段会绕过 `@Observed` 代理，通知发不出去（真机实测：点一下取消勾选，勾还留在屏幕上）。
   * V2 的 `@Trace` 不挑写的是哪个引用，但这里**仍然保留 uid 形式**：回调只传「哪一个」，
   * 由持有列表的一方去查、去改，边界更清楚，也不把模型引用递来递去。
   */
  togglePicture(uid: string): void {
    const target: PictureItem | undefined =
      this.pictures.find((item: PictureItem): boolean => item.uid === uid);
    if (target === undefined) {
      return;
    }
    target.selected = !target.selected;
    if (this.selectionOnly) { this.updateFlowRows(); }
  }

  selectAll(selected: boolean): void {
    const scope: PictureItem[] = selected ? this.visiblePictures : this.pictures;
    for (const item of scope) {
      item.selected = selected;
    }
    if (!selected) { this.selectionOnly = false; }
    if (this.selectionOnly) { this.updateFlowRows(); }
  }

  @Computed
  get allVisibleSelected(): boolean {
    const visible: PictureItem[] = this.visiblePictures;
    return visible.length > 0 && visible.every((item: PictureItem): boolean => item.selected);
  }

  toggleVisibleSelection(): void {
    if (this.allVisibleSelected) { this.invertSelection(); }
    else { this.selectAll(true); }
  }

  invertSelection(): void {
    if (this.visiblePictures.length === 0) {
      this.ui.say('还没有扫描到图片');
      return;
    }
    for (const item of this.visiblePictures) {
      item.selected = !item.selected;
    }
    const remaining: number = this.selectedCount();
    if (this.selectionOnly && remaining === 0) { this.selectionOnly = false; }
    if (this.selectionOnly) { this.updateFlowRows(); }
    this.ui.say('已反选当前结果，共选中 ' + remaining.toString() + ' 张');
  }

  // ------------------------------------------------------------------ 入队

  /** 把选中的图片交给下载队列；ZIP 模式只是换个打包方式，入队走同一条路。 */
  enqueue(destination?: DeliveryTarget): void {
    if (this.selectedCount() === 0) {
      this.ui.say('请先选择图片');
      return;
    }
    const zipMode: boolean = this.mode === 'zip';
    // 实况照片包不能进 ZIP：打包后剩下的只是一个压缩包，解包、播放、存相册全都无从谈起，
    // 所以 add() 会把它们按单文件走，这里的文案要跟着说清楚。
    const liveSelected: boolean = this.pictures.some((item: PictureItem): boolean =>
      item.selected && item.kind === 'livephoto');
    const result: AdmissionResult = DownloadStore.add(this.pictures, this.pageUrl, this.pageTitle,
      zipMode, false, this.nameMode, destination);
    if (result.added === 0) {
      this.ui.say('所选图片已下载或正在下载，没有新增任务');
      return;
    }
    // 批量才跳任务页；只选一张时留在结果页，用网格角标和底部条表示进行中。
    const single: boolean = !zipMode && result.added === 1;
    if (!single) { this.ui.switchTab(TAB_TASKS); }
    if (zipMode && liveSelected) {
      this.ui.say('已加入 ' + result.added.toString() + ' 张图片；实况照片包按单文件下载，不参与打包'
        + (result.skipped() > 0 ? '；跳过 ' + result.skipped().toString() + ' 张重复图片' : ''));
      return;
    }
    this.ui.say('已加入 ' + result.added.toString() + ' 张图片'
      + (result.skipped() > 0 ? '；跳过 ' + result.skipped().toString() + ' 张重复图片' : ''));
  }
}
