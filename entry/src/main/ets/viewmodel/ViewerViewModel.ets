import { common } from '@kit.AbilityKit';
import { fileUri } from '@kit.CoreFileKit';
import { DownloadAvailability, DownloadAvailabilityCache } from '../service/DownloadAvailability';
import { DownloadItem } from '../model/Models';
import { ViewerSlide } from '../model/PreviewAsset';
import { DownloadStore, StoreNotice } from '../service/DownloadStore';
import { ActionOutcome, exportFile, shareFile, shareLivePhoto } from '../service/FileActions';
import { kindOf } from '../theme/Tokens';

export interface ViewerRequest {
  id?: string;
  rename?: boolean;
  ids?: string[];
  transitionId?: string;
  posterUri?: string;
}

/** Downloaded-image viewer state and actions. Router, dialogs and rendering remain in the page. */
@ObservedV2
export class ViewerViewModel {
  @Trace order: string[] = [];
  @Trace slides: ViewerSlide[] = [];
  @Trace index: number = 0;
  @Trace renameAllowed: boolean = true;
  @Trace missing: boolean = false;
  @Trace local: boolean = false;
  @Trace completed: boolean = false;
  @Trace transitionId: string = '';
  @Trace posterId: string = '';
  @Trace posterUri: string = '';

  /**
   * 当前这批图片的快速索引。
   *
   * `refresh()` 原来对每个 id 各做一次 `downloads.find`，1000 张图就是上百万次比较；
   * 而它挂在商店回调上，下载进度每 500ms 还会再触发一次。这里改成一次建表、之后按 id 取。
   */
  private itemById: Map<string, DownloadItem> = new Map<string, DownloadItem>();
  /** slides 的内容签名；只有增删、改名、状态或落盘路径变化时才重建。 */
  private readonly availabilityCache: DownloadAvailabilityCache = new DownloadAvailabilityCache();
  private slideSignature: string = '';
  /** 图库入口启用共享元素；滑图后关闭时应回到当前缩略图，而不是最初那张。 */
  private transitionEnabled: boolean = false;
  private listener: (change?: string) => void = (change: string = 'content'): void => {
    if (change === 'content') { this.refresh(false); }
  };

  start(params: ViewerRequest | undefined): void {
    const startId: string = typeof params?.id === 'string' ? params.id : '';
    this.renameAllowed = params?.rename !== false;
    this.transitionEnabled = typeof params?.transitionId === 'string' && params.transitionId === startId;
    this.transitionId = this.transitionEnabled ? startId : '';
    this.posterId = startId;
    this.posterUri = typeof params?.posterUri === 'string' ? params.posterUri : '';
    const passed: string[] = params?.ids ?? [];
    this.order = passed.length > 0 ? passed : (startId.length > 0 ? [startId] : []);
    const at: number = this.order.indexOf(startId);
    this.index = at >= 0 ? at : 0;
    DownloadStore.subscribe(this.listener);
    this.refresh();
  }

  stop(): void { DownloadStore.unsubscribe(this.listener); }

  takeNotice(): StoreNotice { return DownloadStore.takeNotice(); }

  currentId(): string {
    return this.index >= 0 && this.index < this.slides.length ? this.slides[this.index].id : '';
  }

  item(): DownloadItem | undefined {
    const id: string = this.currentId();
    return id.length > 0 ? this.itemById.get(id) : undefined;
  }

  private slideOf(item: DownloadItem, available: DownloadAvailability): ViewerSlide {
    const landed: boolean = available.original;
    const live: boolean = item.kind === 'livephoto';
    const still: string = available.stillPath;
    const motion: string = available.motionPath;
    const slide: ViewerSlide = new ViewerSlide();
    slide.id = item.id;
    slide.libraryId = landed ? item.id : '';
    slide.downloaded = landed;
    slide.url = item.url;
    slide.sourcePage = item.sourcePage;
    slide.bytes = item.size;
    slide.downloadedAt = item.finishedAt;
    // 实况/长图的媒体比例；预览用它给 MovingPhotoView 一个不变形的居中框。
    slide.width = Number.isFinite(item.imageWidth) ? item.imageWidth : 0;
    slide.height = Number.isFinite(item.imageHeight) ? item.imageHeight : 0;
    slide.src = landed ? fileUri.getUriFromPath(still.length > 0 ? still : item.path) : item.url;
    slide.localPath = landed ? (live ? still : item.path) : '';
    slide.animated = landed && item.animated;
    slide.name = item.name;
    slide.label = live ? '实况' : kindOf(item.name);
    slide.stillPath = still;
    slide.motionPath = motion;
    return slide;
  }

  /** 一页 slides 的内容签名；进度类的 `processed` 不参与，避免下载通知触发整批重建。 */
  private signatureOf(items: DownloadItem[], availability: DownloadAvailability[]): string {
    let signature: string = '';
    for (let index: number = 0; index < items.length; index++) {
      const item: DownloadItem = items[index];
      signature += item.id + '|' + item.status + '|' + item.name + '|' + item.path + '|' + item.stillPath
        + '|' + item.motionPath + '|' + item.size.toString() + '|' + item.finishedAt.toString()
        + '|' + (Number.isFinite(item.imageWidth) ? item.imageWidth : 0).toString() + 'x'
        + (Number.isFinite(item.imageHeight) ? item.imageHeight : 0).toString()
        + '|' + item.url + '|' + item.sourcePage + '|' + item.kind + '|' + (item.animated ? '1' : '0')
        + '|' + availability[index].signature() + ';';
    }
    return signature;
  }

  /** 显式刷新重查文件；商店的高频进度通知仅使元数据已变化的记录失效。 */
  refresh(checkFiles: boolean = true): void {
    const current: string = this.currentId();
    // 先建一次 id → 记录的索引，避免逐个 id 全表扫描。
    const byId: Map<string, DownloadItem> = new Map<string, DownloadItem>();
    for (const entry of DownloadStore.downloads) { byId.set(entry.id, entry); }
    this.itemById = byId;
    const order: string[] = [];
    const found: DownloadItem[] = [];
    for (const id of this.order) {
      const item: DownloadItem | undefined = byId.get(id);
      if (item !== undefined) { order.push(id); found.push(item); }
    }
    const snapshots: Map<string, DownloadAvailability> = this.availabilityCache.refresh(
      found, DownloadStore.exists, checkFiles);
    const availability: DownloadAvailability[] = found.map((item: DownloadItem): DownloadAvailability =>
      snapshots.get(item.id) ?? new DownloadAvailability());
    const signature: string = this.signatureOf(found, availability);
    const slidesStale: boolean = signature !== this.slideSignature || this.slides.length !== order.length;
    this.order = order;
    if (slidesStale) {
      this.slides = found.map((item: DownloadItem, index: number): ViewerSlide => this.slideOf(item, availability[index]));
      this.slideSignature = signature;
    }
    if (this.slides.length === 0) {
      this.missing = true;
      this.local = false;
      this.completed = false;
      return;
    }
    const at: number = order.indexOf(current);
    this.index = at >= 0 ? at : Math.min(Math.max(this.index, 0), this.slides.length - 1);
    if (this.transitionEnabled) { this.transitionId = this.currentId(); }
    this.missing = false;
    this.syncCurrentFlags();
  }

  /** 只更新当前这张的完成态；滑动换页时不需要重建整份 slides。 */
  private syncCurrentFlags(): void {
    const item: DownloadItem | undefined = this.item();
    this.completed = item?.status === 'completed';
    this.local = this.completed && this.slides[this.index]?.downloaded === true;
  }

  setIndex(next: number): void {
    if (next < 0 || next >= this.slides.length) { return; }
    this.index = next;
    // 换页时重新确认这一张，其他图片沿用快照，避免整批同步文件检查。
    const item: DownloadItem | undefined = this.itemById.get(this.slides[next].id);
    if (item === undefined) { this.refresh(false); return; }
    const available: DownloadAvailability = this.availabilityCache.read(item, DownloadStore.exists, true);
    const current: ViewerSlide = this.slides[next];
    const updated: ViewerSlide = this.slideOf(item, available);
    if (current.src !== updated.src || current.localPath !== updated.localPath
      || current.stillPath !== updated.stillPath || current.motionPath !== updated.motionPath
      || current.downloaded !== updated.downloaded) {
      const slides: ViewerSlide[] = this.slides.slice();
      slides[next] = updated;
      this.slides = slides;
      // The next content notification will recalculate the full signature.
      this.slideSignature = '';
    }
    if (this.transitionEnabled) { this.transitionId = this.currentId(); }
    this.syncCurrentFlags();
  }

  missingOriginal(): boolean {
    return this.completed && !this.local;
  }

  recoveringMissing(): boolean {
    const item: DownloadItem | undefined = this.item();
    return item !== undefined && item.missingRecovery && !this.local;
  }

  canRecoverMissing(): boolean {
    const item: DownloadItem | undefined = this.item();
    return item !== undefined && this.missingOriginal()
      && item.origin === 'download' && item.url.length > 0;
  }

  recoverCurrent(): string {
    const item: DownloadItem | undefined = this.item();
    return item === undefined ? 'unavailable' : DownloadStore.recoverMissing(item);
  }

  localHint(): string {
    const item: DownloadItem | undefined = this.item();
    if (this.local && item !== undefined) {
      return [item.note, item.receipt.message].filter((text: string): boolean => text.length > 0).join('；');
    }
    if (this.local) { return ''; }
    if (this.recoveringMissing()) { return '重新下载中，完成后会写回这条图库记录'; }
    if (this.completed) {
      const failure: string = item?.recoveryMessage ?? '';
      return failure.length > 0 ? failure + '，可以再次重试' :
        '应用内文件已不存在，远程预览需要原地址仍可访问';
    }
    if (item !== undefined && (item.status === 'failed' || item.status === 'cancelled')) {
      return '这次下载没有成功，只能看远程原图；重新下载后才能分享、导出或存相册。';
    }
    return '图片还没下载完成，暂时只能看大图，落盘后才能分享、导出或存相册。';
  }

  renameCurrent(name: string): string {
    const item: DownloadItem | undefined = this.item();
    if (item === undefined) { return ''; }
    return DownloadStore.renameDownload(item, name) ? '重命名完成' : '改名失败：名称已存在，或原文件已不在';
  }

  /** Returns true when the page has no surviving neighbor and should close. */
  deleteCurrent(): boolean {
    const item: DownloadItem | undefined = this.item();
    if (item === undefined) { return false; }
    const nextIds: string[] = this.slides.slice(this.index + 1).map((slide: ViewerSlide): string => slide.id);
    const previousIds: string[] = this.slides.slice(0, this.index).reverse()
      .map((slide: ViewerSlide): string => slide.id);
    if (!DownloadStore.trashDownload(item)) { throw new Error('图片或图库信息暂不可用，记录已保留，请重试'); }
    const neighbor: string | undefined = nextIds.find((id: string): boolean => this.order.includes(id))
      ?? previousIds.find((id: string): boolean => this.order.includes(id));
    if (neighbor === undefined) { return true; }
    this.index = this.order.indexOf(neighbor);
    this.refresh();
    return false;
  }

  savePrompt(): string {
    const item: DownloadItem | undefined = this.item();
    if (item?.receipt.target === 'gallery' && item.receipt.status === 'saved') { return 'again'; }
    return item?.receipt.status === 'interrupted' ? 'interrupted' : '';
  }

  saveToGallery(force: boolean = false): void {
    const item: DownloadItem | undefined = this.item();
    if (item !== undefined) { DownloadStore.saveToGallery(item, force); }
  }

  private livePair(item: DownloadItem): boolean {
    if (item.kind !== 'livephoto') { return false; }
    const available: DownloadAvailability = DownloadAvailability.read(item, DownloadStore.exists);
    return available.stillPath.length > 0 && available.motionPath.length > 0;
  }

  async share(context: common.UIAbilityContext): Promise<ActionOutcome> {
    const item: DownloadItem | undefined = this.item();
    if (item === undefined) { return { ok: false, message: '' }; }
    if (this.livePair(item)) {
      return await shareLivePhoto(context, item.stillPath, item.motionPath, item.path, item.name);
    }
    return await shareFile(context, item.path, item.name, false);
  }

  async export(context: common.UIAbilityContext): Promise<ActionOutcome> {
    const item: DownloadItem | undefined = this.item();
    if (item === undefined) { return { ok: false, message: '' }; }
    const outcome: ActionOutcome = await exportFile(context, item.path, item.name);
    if (outcome.ok) { item.exportedAt = Date.now(); DownloadStore.notify(); }
    return outcome;
  }
}
