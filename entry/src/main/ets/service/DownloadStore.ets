import { common } from '@kit.AbilityKit';
import { request, zlib } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { image } from '@kit.ImageKit';
import {
  BatchItem, CollectionRecord, DownloadItem, failureKindOf, orNumber, PictureItem, SavedState, ZipItem
} from '../model/Models';
import { MATERIAL_LEVELS, normalizeEditQuality, normalizeLocation, normalizeQuality } from '../model/SettingsOptions';
import { StoreState } from './StoreState';
import { ReceiptWire } from '../model/SaveReceipt';
import { StatePersistence } from './StatePersistence';
import { DownloadRetryPolicy } from './DownloadRetryPolicy';
import { GripSensor } from './GripSensor';
import { AntiPeep } from './AntiPeep';
import { Naming } from './Naming';
import { MediaFormat } from './MediaFormat';
import { ActionOutcome, activateFolder } from './FileActions';
import { Delivery, DeliveryTarget } from './Delivery';
import { LivePhoto, LivePhotoContent } from './LivePhoto';
import { StillFrames } from './StillFrames';
import { GalleryCoverInfo } from './GalleryCoverInfo';
import { WidgetForms } from '../widget/WidgetForms';
import { WidgetSnapshot } from '../widget/WidgetSnapshot';
import { EditResult, EditTicket } from '../model/ImageEditDocument';
import { AnalysisToken, AssetStamp, LibraryMeta } from '../model/LibraryAsset';
import { EditJournal } from './EditJournal';
import { LIBRARY_CATALOG } from './LibraryCatalog';
import { WebIdentity } from './WebIdentity';
import { SiteSession } from './SiteSession';
import { PreviewGeometry, PreviewSize } from '../util/PreviewGeometry';
import { AdmissionPlan, AdmissionResult, DownloadAdmission } from './DownloadAdmission';
import { CollectionNames } from './CollectionNames';
import { TRASH_STORE, TrashEntry } from './TrashStore';

/** Optional change kind keeps existing no-argument subscribers compatible. */
export type StoreChange = 'content' | 'progress' | 'notice' | 'settings';
export type StoreListener = (change?: StoreChange) => void;

interface ProgressSample {
  bytes: number;
  at: number;
}

/** A page-owned notification; persistent notices require acknowledgement instead of expiring. */
export class StoreNotice {
  text: string = '';
  persistent: boolean = false;
  /** 可选的后续动作：目前只有 'library'（查看刚保存的图片）。 */
  action: string = '';

  constructor(text: string = '', persistent: boolean = false, action: string = '') {
    this.text = text;
    this.persistent = persistent;
    this.action = action;
  }
}

export class DownloadStore {
  static context: common.UIAbilityContext;
  static downloads: DownloadItem[] = [];
  static zips: ZipItem[] = [];
  static batches: BatchItem[] = [];
  static collections: CollectionRecord[] = [];
  static concurrency: number = 3;
  static wifiOnly: boolean = false;
  /** 'system' | 'light' | 'dark' — see applyTheme(). */
  static themeMode: string = 'system';
  static browserUserAgent: string = 'system';
  /** 'adaptive' | 'immersive'. */
  static materialType: string = 'adaptive';
  /** 沉浸光感材质等级：'exquisite' | 'gentle' | 'smooth' | 'adaptive'。 */
  static materialLevel: string = 'adaptive';
  /** Whether the immersive material lights up under touch. */
  static lightEffect: boolean = true;
  /** 预览时是否按 HDR 解码/显示；关闭后统一走 SDR。 */
  static hdrEnabled: boolean = true;
  /** 图库页签里可见的 GIF / 动图 WebP 是否自动播放；关闭后只显示首帧。 */
  static galleryAutoplay: boolean = true;
  /** 智感握姿：主操作是否跟随握持手；开启时同时订阅系统的握持手感知。 */
  static gripEnabled: boolean = false;
  static appLockEnabled: boolean = false;
  static autoLockMinutes: number = 1;
  /** 防窥保护：开启时订阅系统窥视状态，检测到窥视就遮罩内容。 */
  static antiPeepEnabled: boolean = false;
  /**
   * 扫描取图策略：'original' 原图优先（默认）| 'display' 网页显示图 | 'all' 每个候选地址各收一张。
   *
   * 只在发现页扫描的那一刻被读取，下载 / 打包 / 投递都不看这个字段。
   */
  static pictureQuality: string = 'original';
  /**
   * 编辑副本科质：'high' 高质量 JPEG（默认）| 'compact' 体积优先 JPEG | 'lossless' 无损 PNG。
   *
   * 只在保存编辑副本时被读；带透明通道的源仍由 EditExport 强制走 PNG。
   */
  static editQuality: string = 'high';
  /** 下载位置：'app' 应用文件（默认）| 'gallery' 系统相册 | 'custom' 自定义目录。 */
  static downloadLocation: string = 'app';
  /** 用户选的目录；只有 downloadLocation 为 'custom' 时非空。 */
  static customDirUri: string = '';
  static customDirName: string = '';
  /** 最近一次投递到相册 / 自定义目录失败的原因；成功后清空，写在设置页那一行。 */
  static destinationProblem: string = '';
  /** 状态写盘失败的原因；成功后清空，写在设置页「数据」那一节。 */
  static saveProblem: string = '';
  /** 给界面弹一次的提示（投递失败这类商店里拿不到 UI 上下文的事），读出即清空。 */
  static pendingNotice: string = '';
  static pendingNoticePersistent: boolean = false;
  static pendingNoticeAction: string = '';
  /** 刚完成的下载数：短暂汇总成一条「N 张已保存到图库」提示。 */
  private static completionPending: number = 0;
  private static completionTimer: number = -1;
  /** 投递层（第二落点：系统相册 / 自定义目录）；装配见 wireDelivery()。 */
  static delivery: Delivery = new Delivery();
  static active: Map<string, request.agent.Task> = new Map<string, request.agent.Task>();
  static progressSamples: Map<string, ProgressSample> = new Map<string, ProgressSample>();
  /** 用户的 pause() 尚未返回时，区分其 PAUSED 回调与系统自动暂停。 */
  private static pauseRequests: Set<string> = new Set<string>();
  private static resumeRequests: Set<string> = new Set<string>();
  private static foreground: boolean = true;
  private static initialized: boolean = false;
  private static refreshTimer: number = -1;
  private static refreshing: boolean = false;
  private static recovering: boolean = false;
  /** 取消任务的系统清理尚未结束时，不允许同一记录立即重试。 */
  private static cancelRequests: Set<string> = new Set<string>();
  /** 在场页面的刷新回调；Index 常驻，图库预览页挂上来又摘下去。 */
  static listeners: StoreListener[] = [];
  static serial: number = 0;
  static lastProgressSaveAt: number = 0;
  private static lastWidgetProgressAt: number = 0;
  /**
   * 合并落盘的定时器；-1 表示没有排队中的写盘。
   *
   * 进度回调（见 attach）每 500ms 就 notify 一次，并发 7 个任务就是每秒十几次
   * 「整个 downloads 列表 → JSON → 写文件」。进度只是装饰性字段，晚一秒落盘没有影响，
   * 所以高频路径走 `notifyProgress()` 把写盘合并成最多每秒一次；
   * 状态跃迁与用户显式操作仍走 `notify()` 立刻落盘。
   */
  static saveTimer: number = -1;
  /** pump() 正在跑；防止 start() → fail() → pump() 的同步回调把递归压成爆栈。 */
  static pumping: boolean = false;
  /** pump() 在跑的过程中被重入过：外层那一轮结束后要再补一轮。 */
  static pumpAgain: boolean = false;
  /** 同一批次的压缩只能有一个在途调用，恢复时的回调也不能启动第二次。 */
  private static packingBatches: Set<string> = new Set<string>();
  /** Serializes edited-copy commits so concurrent taps cannot overwrite one another's state. */
  private static editQueue: Promise<void> = Promise.resolve();

  static exists(path: string): boolean {
    try { return fs.accessSync(path); } catch (error) { return false; }
  }

  static removeFile(path: string): void {
    try { if (fs.accessSync(path)) { fs.unlinkSync(path); } } catch (error) {}
  }

  private static removeFileChecked(path: string): boolean {
    try {
      if (fs.accessSync(path)) { fs.unlinkSync(path); }
      return !fs.accessSync(path);
    } catch (error) { return false; }
  }

  /**
   * 移动文件，返回是否真的成功。
   *
   * **必须返回结果**：调用方（改名、解散批次）原来在调用后无条件把 `item.path` 改成目标路径，
   * 一旦 `renameSync` 抛异常（源文件被外部删掉、权限、跨设备），记录就指向一个不存在的文件 ——
   * 列表里看着是「已完成」，点开是坏图，分享 / 导出全部失败，而用户毫不知情。
   */
  static moveFile(source: string, target: string): boolean {
    try {
      fs.renameSync(source, target);
      return true;
    } catch (error) {
      return false;
    }
  }

  static initialize(context: common.UIAbilityContext, listener: StoreListener): void {
    DownloadStore.context = context;
    DownloadStore.listeners = [listener];
    DownloadStore.wireDelivery();
    DownloadStore.ensureDirectory(context.filesDir + '/images');
    DownloadStore.ensureDirectory(context.filesDir + '/archives');
    // A previous extraction may have been interrupted before its finally block ran.
    LivePhoto.removeTree(context.filesDir + '/archive-extract');
    DownloadStore.ensureDirectory(context.filesDir + '/archive-extract');
    DownloadStore.ensureDirectory(context.filesDir + '/staging');
    // 实况照片包解出来的静图与视频落在这里，目录名是下载记录的 id（改名不影响它）。
    DownloadStore.ensureDirectory(context.filesDir + '/livephotos');
    const statePath: string = context.filesDir + '/download-state.json';
    if (DownloadStore.exists(statePath)) {
      // 读文件与解析都可能失败（被截断、空文件、权限），失败就当作「没有记录」：
      // 宁可空着启动，也不要拿半份状态去渲染。解码规则全在 StoreState 里，可单独测。
      let parsed: SavedState | undefined = undefined;
      try {
        parsed = StoreState.parse(fs.readTextSync(statePath));
      } catch (error) {
        parsed = undefined;
      }
      DownloadStore.adopt(parsed ?? new SavedState());
    }
    try {
      TRASH_STORE.initialize(context.filesDir);
      for (const entry of TRASH_STORE.list()) {
        const inNormal: boolean = DownloadStore.downloads.some((item: DownloadItem): boolean => item.id === entry.id)
          || DownloadStore.zips.some((item: ZipItem): boolean => item.id === entry.id);
        if (entry.restoreTargets.length > 0) {
          if (inNormal) {
            LIBRARY_CATALOG.restoreMetaSnapshot(entry.id, entry.meta ?? new LibraryMeta())
              .then((): void => TRASH_STORE.finish(entry.id)).catch((): void => {});
          } else { TRASH_STORE.rollbackRestore(entry); }
        } else if (inNormal) { TRASH_STORE.rollbackPending(entry); }
      }
      TRASH_STORE.purgeExpired();
    } catch (error) { DownloadStore.saveProblem = '最近删除读取失败，请检查应用数据'; }
    DownloadStore.initialized = true;
    DownloadStore.recovering = true;
    DownloadStore.recover().finally((): void => {
      DownloadStore.recovering = false;
      DownloadStore.setForeground(DownloadStore.foreground);
    });
    DownloadStore.publishWidget();
    // 状态文件里记着开关：启动时把订阅恢复成和开关一致，否则重启后主操作不再跟随握持手。
    GripSensor.setEnabled(DownloadStore.gripEnabled);
    // 防窥保护同理，但这里不带 context：启动恢复订阅绝不能拉起系统弹窗去打扰用户。
    AntiPeep.setEnabled(DownloadStore.antiPeepEnabled);
    // 自定义目录的持久化授权重启后要重新激活一次；失败只标在设置页那行，不阻断启动。
    DownloadStore.rearmFolder();
  }

  /**
   * 把投递层的注入项接上。
   *
   * `target` 是**函数**而不是值：新任务入队读取当时默认位置，投递沿用已固定的回执目标。
   * `report` 回到 `noteDelivery`，由商店决定怎么写常驻说明与 Toast —— 投递层只负责把文件送到，
   * 不负责怎么告诉用户（同 `service/UiPort.ets` 的分工）。
   *
   * 只在这里装配一次：`initialize` 之前不会有下载完成，所以不会出现「未注入就被调用」。
   */
  private static wireDelivery(): void {
    const delivery: Delivery = DownloadStore.delivery;
    delivery.changed = (): void => { DownloadStore.notify(); };
    delivery.context = (): common.UIAbilityContext => DownloadStore.context;
    delivery.target = (): DeliveryTarget => {
      const target: DeliveryTarget = new DeliveryTarget();
      target.location = DownloadStore.downloadLocation;
      target.folderUri = DownloadStore.customDirUri;
      return target;
    };
    delivery.alive = (path: string): boolean => DownloadStore.exists(path);
    delivery.report = (outcome: ActionOutcome, where: string): void => {
      DownloadStore.noteDelivery(outcome, where);
    };
  }

  /**
   * 重新启用自定义目录的持久化授权。
   *
   * 平台对用户目录**普遍拒绝持久化**（真机实测持久化时就返回「URI forbid to be persisted!」），
   * 所以这条路径经常是失败的那条：失败时把下载位置退回「应用文件」并在设置页那行说明原因，
   * 而不是留着 custom 档让之后每个下载都投递失败、弹一串 Toast。
   * 目录 URI 与名字保留着，用户想继续用就在设置页再选一次。
   */
  static async rearmFolder(): Promise<void> {
    if (DownloadStore.downloadLocation !== 'custom' || DownloadStore.customDirUri.length === 0) {
      return;
    }
    const active: boolean = await activateFolder(DownloadStore.customDirUri);
    if (!active) {
      DownloadStore.downloadLocation = 'app';
      DownloadStore.destinationProblem = '自定义目录授权已失效，已改回应用文件，请重新选择';
      DownloadStore.notify();
    }
  }

  /** 页面挂上刷新回调（预览页用；Index 走 initialize）。 */
  static subscribe(listener: StoreListener): void {
    if (!DownloadStore.listeners.includes(listener)) {
      DownloadStore.listeners.push(listener);
    }
  }

  static unsubscribe(listener: StoreListener): void {
    DownloadStore.listeners = DownloadStore.listeners.filter((entry: StoreListener): boolean => entry !== listener);
  }

  private static setNotice(text: string, persistent: boolean = false, action: string = ''): void {
    DownloadStore.pendingNotice = text;
    DownloadStore.pendingNoticePersistent = persistent;
    DownloadStore.pendingNoticeAction = action;
  }

  /**
   * 下载完成后攒一条汇总提示。
   *
   * 单张任务完成时不立刻弹：批量下载会连续完成十几次，逐条提示只会互相覆盖。
   * 这里合并 1.5 秒内的完成数，只发一条可点「查看」的常驻提示；批次成员不单独计数
   * （它们完成后的结果由批次卡说明）。
   */
  static noteCompleted(): void {
    DownloadStore.completionPending++;
    if (DownloadStore.completionTimer >= 0) { return; }
    DownloadStore.completionTimer = setTimeout((): void => {
      DownloadStore.completionTimer = -1;
      const count: number = DownloadStore.completionPending;
      DownloadStore.completionPending = 0;
      if (count <= 0 || DownloadStore.pendingNoticePersistent) { return; }
      DownloadStore.setNotice(count.toString() + ' 张图片已保存到图库', true, 'library');
      DownloadStore.emit('notice');
    }, 1500);
  }

  /** 读出并清空待提示内容；页面不可见时不要调，否则这条提示就没人看见。 */
  static takeNotice(): StoreNotice {
    const notice: StoreNotice = new StoreNotice(
      DownloadStore.pendingNotice, DownloadStore.pendingNoticePersistent, DownloadStore.pendingNoticeAction);
    DownloadStore.pendingNotice = '';
    DownloadStore.pendingNoticePersistent = false;
    DownloadStore.pendingNoticeAction = '';
    return notice;
  }

  /**
   * Load a persisted state into the live lists.
   *
   * Records are rebuilt as real model instances rather than kept as the plain
   * objects JSON.parse returns: the UI binds to them with @ObjectLink, which
   * only tracks @Observed instances. A state file written by an older build is
   * also missing fields added since, so every value is defaulted here instead
   * of being guarded at each use site.
   */
  static adopt(state: SavedState): void {
    // 补默认值、把裸对象变成 @Observed 实例、归一脏值 —— 全在持久化层，见 service/StoreState.ets。
    // 这里只做赋值，所以可以直接被单测喂一个手搓的 SavedState。
    const safe: SavedState = StoreState.normalized(state);
    DownloadStore.downloads = safe.downloads;
    DownloadStore.zips = safe.zips;
    DownloadStore.batches = safe.batches;
    DownloadStore.collections = safe.collections;
    DownloadStore.concurrency = safe.concurrency;
    DownloadStore.wifiOnly = safe.wifiOnly;
    DownloadStore.themeMode = safe.themeMode;
    DownloadStore.browserUserAgent = safe.browserUserAgent;
    WebIdentity.setMode(safe.browserUserAgent);
    DownloadStore.materialType = safe.materialType;
    DownloadStore.materialLevel = safe.materialLevel;
    DownloadStore.lightEffect = safe.lightEffect;
    DownloadStore.hdrEnabled = safe.hdrEnabled;
    DownloadStore.galleryAutoplay = safe.galleryAutoplay;
    DownloadStore.gripEnabled = safe.gripEnabled;
    DownloadStore.appLockEnabled = safe.appLockEnabled;
    DownloadStore.autoLockMinutes = safe.autoLockMinutes;
    DownloadStore.antiPeepEnabled = safe.antiPeepEnabled;
    DownloadStore.pictureQuality = safe.pictureQuality;
    DownloadStore.editQuality = safe.editQuality;
    DownloadStore.downloadLocation = safe.downloadLocation;
    DownloadStore.customDirUri = safe.customDirUri;
    DownloadStore.customDirName = safe.customDirName;
  }

  static ensureDirectory(path: string): void {
    try {
      if (!fs.accessSync(path)) { fs.mkdirSync(path, true); }
    } catch (error) {}
  }

  /**
   * 通知界面，并**立刻**把状态写盘。
   *
   * 默认出口：状态跃迁（完成 / 失败 / 取消 / 重试）、增删记录、改设置、清空都用它 ——
   * 这些变化晚一秒落盘都可能真的丢东西。高频的下载进度请用 `notifyProgress()`。
   */
  static notify(): boolean {
    // 立刻写盘就等于把排队中的那次合并写盘取代了，先撤掉定时器，免得再白写一遍。
    DownloadStore.cancelPendingSave();
    const saved: boolean = DownloadStore.save();
    DownloadStore.publishWidget();
    DownloadStore.emit();
    return saved;
  }

  /**
   * 进度专用的通知：界面照常刷，但**写盘合并到最多每秒一次**。
   *
   * 下载进度回调每 500ms 来一次（见 attach 里的 lastProgressSaveAt 节流），
   * 并发 7 个任务时每秒会有十几次 notify，每次都把整个 downloads 列表序列化写文件 ——
   * 而 `processed` 只是进度条上的一个数字，晚一秒落盘不影响任何持久化语义。
   */
  static notifyProgress(): void {
    DownloadStore.scheduleSave();
    const now: number = Date.now();
    if (now - DownloadStore.lastWidgetProgressAt >= 15000) {
      DownloadStore.lastWidgetProgressAt = now;
      DownloadStore.publishWidget();
    }
    DownloadStore.emit('progress');
  }

  private static publishWidget(): void {
    if (DownloadStore.context === undefined) { return; }
    WidgetForms.publish(DownloadStore.context.filesDir,
      WidgetSnapshot.from(DownloadStore.downloads, DownloadStore.batches, DownloadStore.antiPeepEnabled));
  }

  /** 把界面回调跑一遍；先取快照，回调里（预览页的 onDelete）可能把自己摘掉。 */
  private static emit(change: StoreChange = 'content'): void {
    for (const listener of DownloadStore.listeners.slice()) {
      listener(change);
    }
  }

  private static scheduleSave(): void {
    if (DownloadStore.saveTimer >= 0) {
      return;
    }
    DownloadStore.saveTimer = setTimeout((): void => {
      DownloadStore.saveTimer = -1;
      DownloadStore.saveProgress();
    }, 1000);
  }

  private static cancelPendingSave(): void {
    if (DownloadStore.saveTimer >= 0) {
      clearTimeout(DownloadStore.saveTimer);
      DownloadStore.saveTimer = -1;
    }
  }

  private static readonly persistence: StatePersistence = new StatePersistence();

  private static snapshot(): SavedState {
    const state: SavedState = new SavedState();
    state.downloads = DownloadStore.downloads;
    state.zips = DownloadStore.zips;
    state.batches = DownloadStore.batches;
    state.collections = DownloadStore.collections;
    state.concurrency = DownloadStore.concurrency;
    state.wifiOnly = DownloadStore.wifiOnly;
    state.themeMode = DownloadStore.themeMode;
    state.browserUserAgent = DownloadStore.browserUserAgent;
    state.materialType = DownloadStore.materialType;
    state.materialLevel = DownloadStore.materialLevel;
    state.lightEffect = DownloadStore.lightEffect;
    state.hdrEnabled = DownloadStore.hdrEnabled;
    state.galleryAutoplay = DownloadStore.galleryAutoplay;
    state.gripEnabled = DownloadStore.gripEnabled;
    state.appLockEnabled = DownloadStore.appLockEnabled;
    state.autoLockMinutes = DownloadStore.autoLockMinutes;
    state.antiPeepEnabled = DownloadStore.antiPeepEnabled;
    state.pictureQuality = DownloadStore.pictureQuality;
    state.editQuality = DownloadStore.editQuality;
    state.downloadLocation = DownloadStore.downloadLocation;
    state.customDirUri = DownloadStore.customDirUri;
    state.customDirName = DownloadStore.customDirName;
    return state;
  }

  static save(): boolean {
    DownloadStore.persistence.invalidate();
    let ok: boolean = false;
    try {
      ok = DownloadStore.persistence.save(DownloadStore.context.filesDir + '/download-state.json',
        StoreState.serialize(DownloadStore.snapshot()));
    } catch (error) {}
    DownloadStore.reportSave(ok);
    return ok;
  }

  private static saveProgress(): void {
    DownloadStore.persistence.invalidate();
    try {
      DownloadStore.persistence.progress(DownloadStore.context.filesDir + '/download-state.json',
        StoreState.serialize(DownloadStore.snapshot()), (ok: boolean): void => DownloadStore.progressSaved(ok));
    } catch (error) { DownloadStore.progressSaved(false); }
  }

  private static progressSaved(ok: boolean): void {
    const previous: string = DownloadStore.saveProblem;
    DownloadStore.reportSave(ok);
    if (previous !== DownloadStore.saveProblem) { DownloadStore.emit('settings'); }
  }

  private static reportSave(ok: boolean): void {
    DownloadStore.saveProblem = ok ? '' : '状态保存失败，设置与记录可能在重启后丢失';
    if (!ok) { console.error('save state failed'); }
  }

  static nextId(): string {
    DownloadStore.serial += 1;
    return Date.now().toString() + '_' + DownloadStore.serial.toString();
  }

  /** Register a validated ZIP copied into the app sandbox. */
  static registerImportedZip(path: string, name: string, count: number): ZipItem {
    try {
      const zip: ZipItem = new ZipItem();
      zip.id = DownloadStore.nextId();
      zip.name = name; zip.path = path; zip.imported = true;
      zip.imageCount = count; zip.size = fs.statSync(path).size; zip.createdAt = Date.now();
      DownloadStore.zips.unshift(zip);
      if (!DownloadStore.save()) {
        DownloadStore.zips = DownloadStore.zips.filter((entry: ZipItem): boolean => entry.id !== zip.id);
        throw new Error('压缩包记录保存失败');
      }
      DownloadStore.notify();
      return zip;
    } catch (error) {
      console.error('DownloadStore.registerImportedZip failed');
      throw error as Error;
    }
  }

  /** Commit extracted images only after every file has been prepared. */
  static registerExtracted(items: DownloadItem[]): void {
    DownloadStore.downloads = items.concat(DownloadStore.downloads);
    if (!DownloadStore.save()) {
      const ids: string[] = items.map((item: DownloadItem): string => item.id);
      DownloadStore.downloads = DownloadStore.downloads.filter((item: DownloadItem): boolean => !ids.includes(item.id));
      throw new Error('图库记录保存失败');
    }
    DownloadStore.notify();
    DownloadStore.backfillCoverSizes().catch((): void => {});
  }

  /** Register a finalized PNG as an independent gallery item after durable state write. */
  static registerEdited(sourceId: string, ticket: EditTicket, result: EditResult,
    label: string = '编辑', token?: AnalysisToken, expectedStamp?: AssetStamp): Promise<DownloadItem> {
    const commit: Promise<DownloadItem> = DownloadStore.editQueue.then((): Promise<DownloadItem> =>
      DownloadStore.registerEditedOnce(sourceId, ticket, result, label, token, expectedStamp));
    DownloadStore.editQueue = commit.then((): void => {}, (): void => {});
    return commit;
  }

  private static async registerEditedOnce(sourceId: string, ticket: EditTicket,
    result: EditResult, label: string, token?: AnalysisToken,
    expectedStamp?: AssetStamp): Promise<DownloadItem> {
    try {
      if (token?.cancelled) { throw new Error('图片超分已取消'); }
      const existing: DownloadItem | undefined = DownloadStore.downloads.find((entry: DownloadItem): boolean =>
        entry.id === ticket.id);
      if (existing !== undefined) {
        if (existing.origin === 'edited' && existing.originalId === sourceId &&
          existing.path === ticket.finalPath && DownloadStore.exists(existing.path)) { return existing; }
        throw new Error('编辑副本编号已占用');
      }
      const source: DownloadItem | undefined = DownloadStore.downloads.find((entry: DownloadItem): boolean =>
        entry.id === sourceId);
      if (source === undefined || source.status !== 'completed' || !DownloadStore.exists(source.path) ||
        ticket.originalId !== sourceId || result.path !== ticket.pendingPath ||
        !DownloadStore.exists(ticket.finalPath) || result.bytes <= 0 ||
        fs.statSync(ticket.finalPath).size !== result.bytes) {
        await EditJournal.rollback(ticket);
        throw new Error('原图或编辑副本已变化');
      }
      if (expectedStamp !== undefined &&
        !DownloadStore.matchesEditedSource(source, expectedStamp)) {
        await EditJournal.rollback(ticket);
        throw new Error('原图或封面已变化');
      }
      const sourcePath: string = source.path;
      const sourceStat: fs.Stat = fs.statSync(sourcePath);
      const extension: string = ticket.extension === 'jpg' ? 'jpg' : 'png';
      const item: DownloadItem = new DownloadItem();
      item.id = ticket.id; item.origin = 'edited'; item.originalId = sourceId;
      item.name = DownloadStore.uniqueName(Naming.editedName(source.name, label, extension),
        DownloadStore.context.filesDir + '/edits');
      item.path = ticket.finalPath; item.sourcePage = source.sourcePage;
      item.collectionId = source.collectionId;
      item.collectionName = source.collectionName;
      item.collectionFolder = source.collectionFolder;
      item.url = ''; item.kind = 'image'; item.animated = false;
      item.status = 'completed'; item.size = result.bytes;
      item.imageWidth = result.width; item.imageHeight = result.height;
      item.processed = result.bytes; item.total = result.bytes;
      item.createdAt = Date.now(); item.finishedAt = item.createdAt;
      const catalogSnapshot: DownloadItem[] = DownloadStore.downloads;
      // Catalog writes before state commit: a failed state write can remove this orphan metadata.
      try {
        await LIBRARY_CATALOG.reconcile([item].concat(catalogSnapshot));
        const tags: string[] = LIBRARY_CATALOG.getMeta(sourceId).tags;
        if (tags.length > 0) { await LIBRARY_CATALOG.changeTags([item.id], tags, []); }
        const stillSource: DownloadItem | undefined = DownloadStore.downloads.find((entry: DownloadItem): boolean =>
          entry.id === sourceId && entry.status === 'completed');
        if (stillSource !== source || source.path !== sourcePath || !DownloadStore.exists(sourcePath)) {
          throw new Error('保存期间原图已变化');
        }
        const currentStat: fs.Stat = fs.statSync(sourcePath);
        if (currentStat.size !== sourceStat.size || currentStat.mtime !== sourceStat.mtime ||
          currentStat.ctime !== sourceStat.ctime) { throw new Error('保存期间原图已变化'); }
        if (expectedStamp !== undefined &&
          !DownloadStore.matchesEditedSource(source, expectedStamp)) {
          throw new Error('保存期间原图或封面已变化');
        }
        if (token?.cancelled) { throw new Error('图片超分已取消'); }
        // Other download mutations may have run while catalog IO was awaited.
        DownloadStore.downloads = [item].concat(DownloadStore.downloads);
        DownloadStore.cancelPendingSave();
        if (!DownloadStore.save()) { throw new Error('编辑副本记录写入失败'); }
      } catch (error) {
        DownloadStore.downloads = DownloadStore.downloads.filter((entry: DownloadItem): boolean =>
          entry.id !== item.id);
        try { await LIBRARY_CATALOG.reconcile(DownloadStore.downloads); } catch (cleanupError) {}
        await EditJournal.rollback(ticket);
        throw new Error('编辑副本登记失败：' + String(error));
      }
      // The state already references the PNG. Journal cleanup is recoverable and must not undo it.
      try { await EditJournal.finish(ticket); } catch (error) {}
      DownloadStore.publishWidget();
      DownloadStore.emit();
      return item;
    } catch (error) {
      console.error('DownloadStore.registerEditedOnce failed');
      throw error as Error;
    }
  }

  private static matchesEditedSource(source: DownloadItem, stamp: AssetStamp): boolean {
    const actualPath: string = source.kind === 'livephoto' ? source.stillPath : source.path;
    if (actualPath !== stamp.path || !DownloadStore.exists(actualPath)) { return false; }
    try {
      const current: fs.Stat = fs.statSync(actualPath);
      return current.size === stamp.bytes && current.mtime === stamp.modified &&
        current.ctime === stamp.changed;
    } catch (error) { return false; }
  }

  /**
   * 在 `directory` 里找一个不与现有文件 / 记录冲突的名字（同名就变 `a (2).png`）。
   *
   * 要查两处：磁盘上真实存在的文件，以及 `downloads` 里已占用的路径（任务刚入队、文件还没落盘）。
   * 单纯查磁盘是不够的 —— 一次入队 20 张同名图时，前面 19 条都还没有文件。
   *
   * 单条改名用它就够；**批量入队不要逐条调**，那是 O(n²)（每条都要扫一遍整张表），
   * 批量路径见 `uniqueNameIn`。
   */
  static uniqueName(name: string, directory: string): string {
    const taken: Set<string> = new Set<string>();
    for (const item of DownloadStore.downloads) {
      taken.add(item.path);
    }
    return DownloadStore.uniqueNameIn(name, directory, taken);
  }

  /**
   * `uniqueName` 的内部实现：已占用的路径由调用方一次算好并**持续维护**。
   *
   * 批量的意义在这里：`add()` 一次入队 N 张图，原来每张都 `downloads.some(...)` 扫全表，
   * 加起来是 O(N²)。现在传入的集合是增量的（每定下一个名字就加进去），整体降到 O(N)。
   */
  private static uniqueNameIn(name: string, directory: string, taken: Set<string>,
    suffixes?: Map<string, number>): string {
    const dot: number = name.lastIndexOf('.');
    const base: string = dot > 0 ? name.substring(0, dot) : name;
    const extension: string = dot > 0 ? name.substring(dot) : '';
    let candidate: string = name;
    const key: string = directory + '/' + name;
    let count: number = suffixes?.get(key) ?? 2;
    while (taken.has(directory + '/' + candidate) || DownloadStore.exists(directory + '/' + candidate)) {
      candidate = base + ' (' + count.toString() + ')' + extension;
      count += 1;
      if (count > 10000) {
        // 兜底：`exists` 在个别平台上会把不存在的文件报成存在（见 AGENT.md 坑 7），
        // 真出现那种情况时这里会一直找下去 —— 宁可给一个可能冲突的名字，也不能把界面卡死。
        break;
      }
    }
    taken.add(directory + '/' + candidate);
    suffixes?.set(key, count);
    return candidate;
  }

  /**
   * 入队：把选中的图片（或实况照片包）变成下载记录。
   *
   * 实况照片包（`kind === 'livephoto'`）**不进 ZIP 批次**：打完包只剩下一个压缩包，
   * 解包、播放、存相册全都无从谈起。它们落在 `filesDir/livephotos`，按整包单文件下载，
   * 下完由 `finishContent()` 解包成静图 + 视频。混合选择时批次里只装真正的图片，
   * 批次号为空的那几条就是实况照片（与「单独下载的图片」同一种记录形态）。
   */
  static add(items: PictureItem[], pageUrl: string, title: string, zipMode: boolean,
    allowCompleted: boolean = false, nameMode: string = 'original', destination?: DeliveryTarget): AdmissionResult {
    const plan: AdmissionPlan = DownloadAdmission.plan(items, DownloadStore.downloads,
      (path: string): boolean => DownloadStore.exists(path), allowCompleted);
    const selected: PictureItem[] = plan.items;
    if (selected.length === 0) { return plan.result; }
    const collectionId: string = CollectionNames.id(pageUrl, Date.now().toString());
    const prior: DownloadItem | undefined = DownloadStore.downloads.find((item: DownloadItem): boolean =>
      item.collectionId === collectionId && item.collectionFolder.length > 0);
    const priorZip: ZipItem | undefined = DownloadStore.zips.find((item: ZipItem): boolean =>
      item.collectionId === collectionId && item.collectionFolder.length > 0);
    const collectionName: string = prior?.collectionName ?? priorZip?.collectionName ?? CollectionNames.label(title);
    const collectionFolder: string = prior?.collectionFolder ?? priorZip?.collectionFolder
      ?? CollectionNames.folder(title, collectionId);
    const packable: number = selected.filter((item: PictureItem): boolean =>
      item.kind !== 'livephoto').length;
    let batchId: string = '';
    if (zipMode && packable > 0) {
      batchId = DownloadStore.nextId();
      const batch: BatchItem = new BatchItem();
      batch.id = batchId;
      const titleName: string = Naming.clean(title, '网页图片_' + Date.now().toString());
      batch.name = titleName.toLowerCase().endsWith('.zip') ? titleName : titleName + '.zip';
      batch.sourcePage = pageUrl;
      batch.collectionId = collectionId;
      batch.collectionName = collectionName;
      batch.collectionFolder = collectionFolder;
      DownloadStore.delivery.reserve(batch.receipt, true, destination);
      DownloadStore.batches.unshift(batch);
      DownloadStore.ensureDirectory(DownloadStore.context.filesDir + '/staging/' + batchId);
    }
    const filesDir: string = DownloadStore.context.filesDir;
    DownloadStore.ensureDirectory(filesDir + '/livephotos');
    // 已占用的路径**一次收全**：这一步原来藏在 uniqueName 里，导致每入队一条都要扫一遍整张
    // downloads 表（一次选 200 张就是 200×200 次比较）。集合是增量的，uniqueNameIn 每定下
    // 一个名字就把它加进来，所以后面各条不会再看到重复。
    const taken: Set<string> = new Set<string>();
    for (const existing of DownloadStore.downloads) {
      taken.add(existing.path);
    }
    const suffixes: Map<string, number> = new Map<string, number>();
    const preparedDirectories: Set<string> = new Set<string>();
    for (let i: number = 0; i < selected.length; i++) {
      const source: PictureItem = selected[i];
      const item: DownloadItem = new DownloadItem();
      item.id = DownloadStore.nextId();
      item.url = source.url;
      item.name = CollectionNames.filename(source, title, i + 1, nameMode);
      item.userNamed = source.userNamed || nameMode === 'numbered';
      // 批量直链没有共同网页；逐张用自身 URL 作 Referer，与地址栏直链行为一致。
      item.sourcePage = pageUrl.length > 0 ? pageUrl : source.url;
      item.collectionId = collectionId;
      item.collectionName = collectionName;
      item.collectionFolder = collectionFolder;
      item.createdAt = Date.now();
      item.kind = source.kind === 'livephoto' ? 'livephoto' : 'image';
      // 微博这类站点的实况照片是「静图 + 单独的视频」：记下动态地址，下载完再打包成 .livp。
      item.motionUrl = item.kind === 'livephoto' ? source.motionUrl : '';
      if (item.motionUrl.length > 0) { item.name = Naming.withExtension(item.name, 'livp'); }
      const packed: boolean = batchId.length > 0 && item.kind !== 'livephoto';
      item.batchId = packed ? batchId : '';
      // Members retain the same plan if the user later abandons packing and retries them separately.
      DownloadStore.delivery.reserve(item.receipt, packed, destination);
      const dir: string = item.kind === 'livephoto'
        ? filesDir + '/livephotos/' + collectionFolder
        : (packed ? filesDir + '/staging/' + batchId : filesDir + '/images/' + collectionFolder);
      if (!preparedDirectories.has(dir)) {
        DownloadStore.ensureDirectory(dir); preparedDirectories.add(dir);
      }
      item.name = DownloadStore.uniqueNameIn(item.name, dir, taken, suffixes);
      item.path = dir + '/' + item.name;
      DownloadStore.downloads.unshift(item);
    }
    let collection: CollectionRecord | undefined = DownloadStore.collections.find((entry: CollectionRecord): boolean =>
      entry.id === collectionId);
    if (collection === undefined) {
      collection = new CollectionRecord();
      collection.id = collectionId; collection.name = collectionName;
      DownloadStore.collections.push(collection);
    }
    collection.added += plan.result.added;
    collection.skipped += plan.result.skipped();
    DownloadStore.notify();
    DownloadStore.pump();
    return plan.result;
  }

  /** Names shown before enqueue use the same admission, naming and collision logic as add(). */
  static previewNames(items: PictureItem[], pageUrl: string, title: string, zipMode: boolean,
    nameMode: string, limit: number = 3): string[] {
    const selected: PictureItem[] = DownloadAdmission.plan(items, DownloadStore.downloads,
      (path: string): boolean => DownloadStore.exists(path)).items;
    const collectionId: string = CollectionNames.id(pageUrl, 'preview');
    const prior: DownloadItem | undefined = DownloadStore.downloads.find((item: DownloadItem): boolean =>
      item.collectionId === collectionId && item.collectionFolder.length > 0);
    const priorZip: ZipItem | undefined = DownloadStore.zips.find((item: ZipItem): boolean =>
      item.collectionId === collectionId && item.collectionFolder.length > 0);
    const folder: string = prior?.collectionFolder ?? priorZip?.collectionFolder
      ?? CollectionNames.folder(title, collectionId);
    const taken: Set<string> = new Set<string>();
    for (const item of DownloadStore.downloads) { taken.add(item.path); }
    const names: string[] = [];
    for (let index: number = 0; index < selected.length && index < limit; index++) {
      const picture: PictureItem = selected[index];
      const packed: boolean = zipMode && picture.kind !== 'livephoto';
      const dir: string = DownloadStore.context.filesDir + (packed ? '/staging/preview'
        : picture.kind === 'livephoto' ? '/livephotos/' + folder : '/images/' + folder);
      names.push(DownloadStore.uniqueNameIn(CollectionNames.filename(picture, title, index + 1, nameMode), dir, taken));
    }
    return names;
  }

  static setConcurrency(value: number): void {
    DownloadStore.concurrency = Math.max(1, Math.min(10, value));
    DownloadStore.notify();
    DownloadStore.pump();
  }

  /** 只影响此后创建的请求；已经运行的请求使用创建时的网络策略。 */
  static setWifiOnly(value: boolean): void {
    DownloadStore.wifiOnly = value;
    DownloadStore.notify();
  }

  static setThemeMode(value: string): void {
    DownloadStore.themeMode = value;
    DownloadStore.notify();
  }

  static setBrowserUserAgent(value: string): void {
    DownloadStore.browserUserAgent = value;
    WebIdentity.setMode(value);
    DownloadStore.notify();
  }

  static setMaterialType(value: string): void {
    DownloadStore.materialType = value;
    DownloadStore.notify();
  }

  /**
   * 沉浸光感材质等级。
   *
   * 存的是语义 id 而不是 hdsMaterial.MaterialLevel 的数值：状态文件读起来是
   * 'exquisite' / 'gentle' / 'smooth' / 'adaptive'，换 SDK 版本也不会因为枚举重排而错位。
   */
  static setMaterialLevel(value: string): void {
    DownloadStore.materialLevel = MATERIAL_LEVELS.normalize(value);
    DownloadStore.notify();
  }

  static setLightEffect(value: boolean): void {
    DownloadStore.lightEffect = value;
    DownloadStore.notify();
  }

  /** HDR 只影响之后的预览解码；已打开的预览在重新进入时生效。 */
  static setHdrEnabled(value: boolean): void {
    DownloadStore.hdrEnabled = value;
    DownloadStore.notify();
  }

  /** 图库动图自动播放；列表在下次可见性变化时按新值启停。 */
  static setGalleryAutoplay(value: boolean): void {
    DownloadStore.galleryAutoplay = value;
    DownloadStore.notify();
  }

  /**
   * 智感握姿开关。
   *
   * 开关本身就是订阅的开关：打开才订阅系统握持手感知，关掉就取消订阅，
   * 不常驻监听。是否成功由 GripSensor 记录，界面读 `supported` / `problem`。
   */
  static setGripEnabled(value: boolean): void {
    DownloadStore.gripEnabled = value;
    GripSensor.setEnabled(value);
    DownloadStore.notify();
  }

  static setAppLockEnabled(value: boolean): void {
    DownloadStore.appLockEnabled = value;
    DownloadStore.notify();
  }

  static setAutoLockMinutes(minutes: number): void {
    if (minutes !== 0 && minutes !== 1 && minutes !== 5 && minutes !== 15) { return; }
    DownloadStore.autoLockMinutes = minutes;
    DownloadStore.notify();
  }

  /**
   * 防窥保护开关：这里**只存值**，不顺手调 AntiPeep.setEnabled()。
   *
   * 与智感握姿的区别在于：拉订阅时若系统开关没开，要拉起 requestAntiPeepOptions 弹窗，
   * 而那需要界面手上的 UIAbilityContext。所以订阅由 Index.pickAntiPeep() 单独驱动，
   * 启动恢复那次由 initialize() 直接调（不带 context，绝不弹窗）。
   */
  static setAntiPeepEnabled(value: boolean): void {
    DownloadStore.antiPeepEnabled = value;
    DownloadStore.notify();
  }

  /**
   * 下载位置：'app' | 'gallery' | 'custom'。
   *
   * 「自定义目录」的 URI 由 Index 的 chooseCustomDir()（目录选择器回来之后）单独写
   * （setCustomDir），
   * 所以这里只切档位：选自定义却没有目录时会被 normalizeLocation 挡回应用文件，
   * 界面因此必须先把目录选出来再落档位。
   */
  static setDownloadLocation(value: string): void {
    DownloadStore.downloadLocation = normalizeLocation(value, DownloadStore.customDirUri);
    DownloadStore.destinationProblem = '';
    DownloadStore.notify();
  }

  /**
   * 扫描取图策略：'all' | 'original' | 'display'。
   *
   * 只落盘、没有任何副作用：它只在发现页下一次扫描时被读，正在下载的任务不受影响。
   */
  static setPictureQuality(value: string): void {
    DownloadStore.pictureQuality = normalizeQuality(value);
    DownloadStore.notify();
  }

  /**
   * 编辑副本科质：'high' | 'compact' | 'lossless'。
   *
   * 只影响之后保存的编辑副本；已保存的副本不重编码。
   */
  static setEditQuality(value: string): void {
    DownloadStore.editQuality = normalizeEditQuality(value);
    DownloadStore.notify();
  }

  /** 记下用户选的目录，并直接把下载位置切到「自定义目录」。 */
  static setCustomDir(uri: string, name: string): void {
    DownloadStore.customDirUri = uri;
    DownloadStore.customDirName = name;
    DownloadStore.downloadLocation = normalizeLocation('custom', uri);
    DownloadStore.destinationProblem = '';
    DownloadStore.notify();
  }

  /** Bytes currently held by downloaded images and archives. */
  static usedBytes(): number {
    let total: number = 0;
    for (const item of DownloadStore.downloads) {
      // 实况照片占了两份：原始包（size）+ 解出来的静图与视频（auxSize）。
      total += orNumber(item.size, 0) + orNumber(item.auxSize, 0);
    }
    for (const zip of DownloadStore.zips) {
      total += orNumber(zip.size, 0);
    }
    return total;
  }

  /**
   * Delete downloaded originals and archives, preserving independent edited copies.
   *
   * A file that cannot be removed keeps its record for an explicit retry. Staging
   * directories of active batches are left alone until their transfer stops.
   */
  static clearAll(): boolean {
    // **先掐掉在飞的下载**：只清记录不停任务的话，任务还在写文件，晚到的 completed 回调
    // 会把它标成已完成、甚至再投递一份到相册 —— 用户看到的却是「已清空」。
    // 先标 cancelled 是关键：complete() / fail() 开头都会因此直接返回，晚到的回调变成空操作。
    const priorStatuses: Map<string, string> = new Map(DownloadStore.downloads.map(
      (item: DownloadItem): [string, string] => [item.id, item.status]));
    DownloadStore.abortAll();
    const retained: DownloadItem[] = [];
    for (const item of DownloadStore.downloads) {
      if (item.origin === 'edited') { retained.push(item); continue; }
      if (!DownloadStore.removeFileChecked(item.path)) {
        item.status = priorStatuses.get(item.id) === 'completed' ? 'completed' : 'cancelled';
        item.batchId = '';
        retained.push(item);
        continue;
      }
      // 实况照片还有一整个解包目录（静图 + 视频），以及缓存里的首帧。
      LivePhoto.removeTree(DownloadStore.livePhotoDir(item.id));
      DownloadStore.removeEmptyCollectionDir(item.path, item.collectionFolder);
    }
    const retainedZips: ZipItem[] = [];
    for (const zip of DownloadStore.zips) {
      if (!DownloadStore.removeFileChecked(zip.path)) { retainedZips.push(zip); }
      else { DownloadStore.removeEmptyCollectionDir(zip.path, zip.collectionFolder); }
    }
    for (const batch of DownloadStore.batches) {
      if (batch.status === 'downloading' || batch.status === 'packing') {
        continue;
      }
      DownloadStore.removeDirectory(DownloadStore.context.filesDir + '/staging/' + batch.id);
    }
    DownloadStore.downloads = retained;
    DownloadStore.zips = retainedZips;
    DownloadStore.batches = [];
    DownloadStore.pruneCollections();
    StillFrames.clear();
    DownloadStore.notify();
    return retained.every((item: DownloadItem): boolean => item.origin === 'edited') && retainedZips.length === 0;
  }

  /**
   * 停掉所有在飞的下载（清空记录前用）。
   *
   * 不走 `cancel()`：那个是单条的用户操作，会 notify + checkBatch + pump；
   * 清空场景下列表马上就要被清空，pump 出来反而会重新拉起任务。
   *
   * `stop()` / `request.agent.remove()` 都是异步的，这里不 await —— 状态已在上面标成
   * cancelled，晚到的回调不会再生效，剩下的只是让系统把传输资源收回去。
   */
  private static abortAll(): void {
    for (const item of DownloadStore.downloads) {
      if (item.origin === 'edited' || item.origin === 'extracted') { continue; }
      item.status = 'cancelled';
      const task: request.agent.Task | undefined = DownloadStore.active.get(item.id);
      if (task !== undefined) {
        try { task.stop(); } catch (error) {}
      }
      if (canIUse('SystemCapability.Request.FileTransferAgent')) {
        if (item.taskId.length === 0) { continue; }
        try {
          // @SuppressWarnings syscap
          request.agent.remove(item.taskId);
        } catch (error) {}
      }
    }
    DownloadStore.active.clear();
  }

  /**
   * Remove staging leftovers from interrupted packs and report the bytes freed.
   * Batches that are still in flight keep their staging directory.
   */
  static cleanStaging(): number {
    const root: string = DownloadStore.context.filesDir + '/staging';
    const busy: string[] = DownloadStore.batches
      .filter((batch: BatchItem): boolean => batch.status === 'downloading' || batch.status === 'packing')
      .map((batch: BatchItem): string => batch.id);
    let freed: number = 0;
    try {
      for (const entry of fs.listFileSync(root)) {
        if (busy.includes(entry)) {
          continue;
        }
        const directory: string = root + '/' + entry;
        try {
          for (const file of fs.listFileSync(directory)) {
            const path: string = directory + '/' + file;
            try {
              freed += fs.statSync(path).size;
            } catch (error) {
            }
            DownloadStore.removeFile(path);
          }
        } catch (error) {
        }
        DownloadStore.removeDirectory(directory);
      }
    } catch (error) {
    }
    return freed;
  }

  static removeDirectory(path: string): void {
    try {
      if (fs.accessSync(path)) {
        fs.rmdirSync(path);
      }
    } catch (error) {
    }
  }

  private static removeEmptyCollectionDir(path: string, folder: string): void {
    if (folder.length === 0) { return; }
    const directory: string = path.substring(0, path.lastIndexOf('/'));
    if (!directory.endsWith('/' + folder)) { return; }
    // rmdirSync 会递归删除目录内容：这里必须先确认目录真的空了，
    // 否则从同一来源删掉一张图会把该来源目录里其它图片一起删掉。
    try {
      if (fs.listFileSync(directory).length > 0) { return; }
    } catch (error) {
      return;
    }
    DownloadStore.removeDirectory(directory);
  }

  private static pruneCollections(): void {
    const live: Set<string> = new Set<string>();
    for (const item of DownloadStore.downloads) {
      if (item.origin === 'download' && item.collectionId.length > 0) { live.add(item.collectionId); }
    }
    for (const zip of DownloadStore.zips) { if (zip.collectionId.length > 0) { live.add(zip.collectionId); } }
    for (const batch of DownloadStore.batches) { if (batch.collectionId.length > 0) { live.add(batch.collectionId); } }
    DownloadStore.collections = DownloadStore.collections.filter((item: CollectionRecord): boolean => live.has(item.id));
  }

  /**
   * 把队列里排在前面的任务推到并发上限。
   *
   * **必须防重入**：`start()` 在「本机没有 FileTransferAgent」这条路上会**同步**走到
   * `fail()`，而 `fail()` 结尾又调 `pump()` —— 原来的写法每个排队任务都会压一层栈，
   * 几百张图的队列直接爆栈（而且每层还写一次状态文件）。这里把重入记成标记，
   * 等外层这一轮跑完再用 `do/while` 补一轮，递归就变成了迭代。
   */
  static pump(): void {
    if (DownloadStore.pumping) {
      DownloadStore.pumpAgain = true;
      return;
    }
    DownloadStore.pumping = true;
    do {
      DownloadStore.pumpAgain = false;
      DownloadStore.pumpRound();
    } while (DownloadStore.pumpAgain);
    DownloadStore.pumping = false;
  }

  private static pumpRound(): void {
    const limit: number = DownloadStore.concurrency;
    // 原来每轮 while 都要 filter 一遍整表来数在跑几个，n 个任务就是 O(n²)；
    // 这里只数一次，之后自己维护这个计数。
    let running: number = 0;
    for (const item of DownloadStore.downloads) {
      if (item.status === 'running' || item.status === 'starting' || item.status === 'waiting'
        || item.status === 'paused') {
        running++;
      }
    }
    while (running < limit) {
      const next: DownloadItem | undefined =
        DownloadStore.downloads.find((item: DownloadItem): boolean => item.status === 'queued');
      if (next === undefined) {
        break;
      }
      next.status = 'starting';
      running++;
      DownloadStore.notify();
      DownloadStore.start(next);
    }
  }

  static async start(item: DownloadItem): Promise<void> {
    if (canIUse('SystemCapability.Request.FileTransferAgent')) {
      try {
        const headers: Record<string, string> = {};
        headers['User-Agent'] = WebIdentity.userAgent();
        if (item.sourcePage.startsWith('http')) { headers['Referer'] = item.sourcePage; }
        const cookie: string = SiteSession.cookieFor(item.url);
        if (cookie.length > 0) { headers['Cookie'] = cookie; }
        // @SuppressWarnings syscap
        const config: request.agent.Config = {
          action: request.agent.Action.DOWNLOAD,
          url: item.url,
          saveas: item.path,
          mode: request.agent.Mode.BACKGROUND,
          overwrite: true,
          network: DownloadStore.wifiOnly && !item.forceAnyNetwork
            ? request.agent.Network.WIFI : request.agent.Network.ANY,
          metered: true,
          gauge: true,
          headers: headers
        };
        // @SuppressWarnings syscap
        const task: request.agent.Task = await request.agent.create(DownloadStore.context, config);
        if (item.status === 'cancelled') {
          try {
            // @SuppressWarnings syscap
            await request.agent.remove(task.tid);
          } catch (error) {}
          return;
        }
        item.taskId = task.tid;
        item.status = 'running';
        DownloadStore.attach(item, task);
        DownloadStore.notify();
        await task.start();
      } catch (error) {
        DownloadStore.fail(item, String(error));
      }
    } else {
      DownloadStore.fail(item, '当前设备不支持后台下载服务');
    }
  }

  static attach(item: DownloadItem, task: request.agent.Task): void {
    DownloadStore.active.set(item.id, task);
    task.on('progress', (progress: request.agent.Progress): void => {
      if (!DownloadStore.acceptsAgentEvent(item, task.tid)) { return; }
      const nextStatus: string = DownloadStore.agentStatus(item.status, progress.state,
        DownloadStore.pauseRequests.has(item.id));
      const statusChanged: boolean = nextStatus !== item.status;
      if (statusChanged) {
        item.status = nextStatus;
        item.speedBps = 0;
        item.etaSeconds = 0;
        DownloadStore.progressSamples.delete(item.id);
      }
      // 系统未提供 WAITING 原因；仅 Wi-Fi 策略可提示其网络限制，其余保持未知。
      item.waitReason = nextStatus === 'waiting' ? DownloadStore.waitReasonOf(item, progress.state) : '';
      item.processed = progress.processed;
      item.total = progress.sizes.length > 0 ? progress.sizes[0] : 0;
      const now: number = Date.now();
      const previous: ProgressSample | undefined = DownloadStore.progressSamples.get(item.id);
      if (item.status === 'waiting' || item.status === 'paused') {
        item.speedBps = 0;
        item.etaSeconds = 0;
        DownloadStore.progressSamples.delete(item.id);
      } else if (previous === undefined || progress.processed < previous.bytes) {
        DownloadStore.progressSamples.set(item.id, { bytes: progress.processed, at: now });
        item.speedBps = 0;
        item.etaSeconds = 0;
      } else if (now - previous.at >= 1000) {
        const delta: number = progress.processed - previous.bytes;
        item.speedBps = delta > 0 ? Math.round(delta * 1000 / (now - previous.at)) : 0;
        item.etaSeconds = item.total > item.processed && item.speedBps > 0
          ? Math.ceil((item.total - item.processed) / item.speedBps) : 0;
        DownloadStore.progressSamples.set(item.id, { bytes: progress.processed, at: now });
      }
      if (statusChanged) {
        DownloadStore.notify();
      } else if (Date.now() - DownloadStore.lastProgressSaveAt >= 500) {
        DownloadStore.lastProgressSaveAt = Date.now();
        // 进度专用：界面每 500ms 刷新，但写盘合并到最多每秒一次。
        DownloadStore.notifyProgress();
      }
    });
    task.on('response', (response: request.agent.HttpResponse): void => {
      if (!DownloadStore.acceptsAgentEvent(item, task.tid)) { return; }
      if (item.recoveryMessage === '正在确认继续位置') {
        item.recoveryMessage = response.statusCode === 206 ? '服务器已接受分段请求'
          : response.statusCode === 200 ? '本次从头重新下载' : '继续位置尚未确认';
        DownloadStore.notify();
      }
      const contentTypes: string[] | undefined = response.headers.get('content-type') ?? response.headers.get('Content-Type');
      item.error = DownloadStore.responseError(response.statusCode, contentTypes?.[0] ?? '', item.kind);
      if (response.statusCode >= 400) { return; }
      // 实况照片包不是图片：服务器一般回 application/octet-stream 或 application/zip，
      // 这里不能按「不是 image/ 就判失败」来卡，也不能按图片 Content-Type 改扩展名
      // （把 `.livp` 改成 `.zip` / `.jpg` 会让解包与用户拿到的文件名都对不上）。
      const isLivePhoto: boolean = item.kind === 'livephoto';
      const values: string[] | undefined = response.headers.get('content-disposition') ?? response.headers.get('Content-Disposition');
      if (!item.userNamed && values !== undefined && values.length > 0) {
        const match: RegExpExecArray | null = new RegExp("filename\\*?=(?:UTF-8'')?\\\"?([^\\\";]+)", 'i').exec(values[0]);
        if (match !== null && match.length > 1) {
          let proposed: string = match[1];
          try { proposed = decodeURIComponent(proposed); } catch (error) {}
          item.name = Naming.clean(proposed, item.name);
        }
      }
      if (!isLivePhoto && contentTypes !== undefined && contentTypes.length > 0
        && contentTypes[0].toLowerCase().startsWith('image/')) {
        const extension: string = Naming.imageExtension(contentTypes[0]);
        if (extension.length > 0) { item.name = Naming.withExtension(item.name, extension); }
      }
    });
    task.on('completed', (): void => {
      if (DownloadStore.acceptsAgentEvent(item, task.tid)) { DownloadStore.complete(item); }
    });
    task.on('failed', (): void => {
      if (DownloadStore.acceptsAgentEvent(item, task.tid)) {
        DownloadStore.fail(item, '网络连接中断或系统下载失败');
      }
    });
  }

  static responseError(statusCode: number, contentType: string, kind: string): string {
    if (statusCode >= 400) { return 'HTTP ' + statusCode.toString(); }
    if (kind !== 'livephoto' && contentType.length > 0 && !contentType.toLowerCase().startsWith('image/')) {
      const type: string = contentType.toLowerCase();
      if (type.startsWith('text/html') || type.startsWith('application/json')) {
        return '服务器返回网页，可能需要登录或防盗链';
      }
      return '服务器返回的不是图片';
    }
    return '';
  }

  /** 旧任务在重试后可能迟到；已结束任务的进度与响应也不能再改写记录。 */
  static acceptsAgentEvent(item: DownloadItem, taskId: string): boolean {
    return taskId.length > 0 && item.taskId === taskId && item.status !== 'cancelled'
      && item.status !== 'failed' && item.status !== 'completed';
  }

  /**
   * 系统 WAITING 的提示线索。
   *
   * 平台只给一个 WAITING，不区分网络与资源；仅 Wi-Fi 任务标记策略限制，
   * 其他任务不推断为资源不足。旧状态中的 resource 由界面显示为通用等待说明。
   */
  static waitReasonOf(item: DownloadItem, state: request.agent.State): string {
    if (canIUse('SystemCapability.Request.FileTransferAgent')) {
      // @SuppressWarnings syscap
      if (state === request.agent.State.RETRYING) { return 'retry'; }
      if (DownloadStore.wifiOnly && !item.forceAnyNetwork) { return 'wifi'; }
      return '';
    }
    return '';
  }

  /** 系统等待网络或资源时暂停测速；手动暂停由用户继续，不被迟到的进度回调覆盖。 */
  static agentStatus(current: string, state: request.agent.State, userPausePending: boolean = false): string {
    if (canIUse('SystemCapability.Request.FileTransferAgent')) {
      if (current === 'paused') { return current; }
      // @SuppressWarnings syscap
      if (state === request.agent.State.PAUSED && userPausePending
        && (current === 'starting' || current === 'running' || current === 'waiting')) { return 'paused'; }
      // @SuppressWarnings syscap
      if ((state === request.agent.State.WAITING || state === request.agent.State.PAUSED)
        && (current === 'starting' || current === 'running' || current === 'waiting')) {
        return 'waiting';
      }
      // @SuppressWarnings syscap
      if ((state === request.agent.State.RUNNING || state === request.agent.State.RETRYING)
        && current === 'waiting') {
        return 'running';
      }
      return current;
    }
    return current;
  }

  static async complete(item: DownloadItem): Promise<void> {
    if (item.status === 'completed' || item.status === 'cancelled') { return; }
    const restoringMissing: boolean = item.missingRecovery;
    try {
      if (item.error.length > 0) {
        DownloadStore.removeFile(item.path);
        DownloadStore.fail(item, item.error);
        return;
      }
      if (!fs.accessSync(item.path)) { DownloadStore.fail(item, '下载文件不存在'); return; }
      const dir: string = item.path.substring(0, item.path.lastIndexOf('/'));
      const desired: string = dir + '/' + item.name;
      if (desired !== item.path && fs.accessSync(desired)) {
        item.name = DownloadStore.uniqueName(item.name, dir);
      }
      const finalPath: string = dir + '/' + item.name;
      if (finalPath !== item.path) { fs.renameSync(item.path, finalPath); item.path = finalPath; }
      item.status = 'completed';
      item.missingRecovery = false;
      item.recoveryMessage = '';
      item.error = '';
      item.waitReason = '';
      if (!restoringMissing) { item.finishedAt = Date.now(); }
      try {
        item.size = fs.statSync(finalPath).size;
      } catch (error) {
        item.size = item.total;
      }
      // 微博这类站点的实况照片是「静图 + 独立视频」：下完静图后补下视频并打包成 .livp，
      // 后面的解包、播放、存相册都走普通实况照片那条路。
      if (item.kind === 'livephoto' && item.motionUrl.length > 0) {
        await DownloadStore.packLivePhoto(item, finalPath);
        try { item.size = fs.statSync(item.path).size; } catch (error) { item.size = item.total; }
      }
      // 落盘之后的「内容加工」：动图标记 / 实况照片解包。投递（存相册）跟在它后面 ——
      // 实况照片要把解出来的静图与视频一起送进相册，没解完就没有可投递的东西。
      try {
        await DownloadStore.finishContent(item);
      } catch (error) {
        item.note = '内容处理失败，已保留原文件';
        DownloadStore.setNotice(item.note, true);
        console.error('finish content failed');
      }
      DownloadStore.active.delete(item.id);
      DownloadStore.progressSamples.delete(item.id);
      DownloadStore.notify();
      if (item.batchId.length === 0) { DownloadStore.noteCompleted(); }
      if (canIUse('SystemCapability.Request.FileTransferAgent')) {
        if (item.taskId.length > 0) {
          try {
            // @SuppressWarnings syscap
            await request.agent.remove(item.taskId);
          } catch (error) {}
        }
      }
      DownloadStore.checkBatch(item.batchId);
      DownloadStore.pump();
      // 缺失文件恢复只补回应用内原件，不能重复写入相册或用户选择的外部目录。
      if (!restoringMissing) { DownloadStore.delivery.deliver(item); }
    } catch (error) {
      DownloadStore.fail(item, '保存下载文件失败：' + String(error));
    }
  }

  /**
   * 把「静图 + 独立视频」合成 `.livp`（实况照片包就是一个 ZIP）。
   *
   * 静图已经落在 item.path 上；先用临时名挪开，再补下动态部分，最后用 zlib 打成一个包。
   * 任何一步失败都退回普通图片（保留静图）并留一句提示，不让一次下载因此判失败。
   */
  private static async packLivePhoto(item: DownloadItem, stillPath: string): Promise<void> {
    const dir: string = stillPath.substring(0, stillPath.lastIndexOf('/'));
    const urlExtension: string = MediaFormat.extensionOf(item.url);
    const extension: string = urlExtension.length > 0 ? urlExtension : 'jpg';
    const tempStill: string = dir + '/' + item.id + '.still.' + extension;
    const tempMotion: string = dir + '/' + item.id + '.motion.mov';
    try {
      fs.renameSync(stillPath, tempStill);
    } catch (error) {
      DownloadStore.degradeLivePhoto(item, stillPath, extension, '实况照片合成失败，已保存静图');
      return;
    }
    // 微博也可能把动态 GIF/WebP 作为静图地址；LIVP 封面必须是可解码的单帧图片。
    const cover: string = await DownloadStore.livePhotoCover(tempStill, extension,
      dir + '/' + item.id + '.still.png');
    if (cover.length === 0) {
      DownloadStore.degradeLivePhoto(item, tempStill, extension, '实况封面转换失败，已保存原图');
      return;
    }
    const motionReady: boolean = await DownloadStore.fetchFile(item.motionUrl, tempMotion, item.sourcePage);
    if (!motionReady) {
      DownloadStore.removeFile(tempMotion);
      if (cover !== tempStill) { DownloadStore.removeFile(cover); }
      DownloadStore.degradeLivePhoto(item, tempStill, extension, '动态部分下载失败，已保存静图');
      return;
    }
    // zlib 只认 `.zip` 结尾的输出名（不是 .zip 时它会在后面再补一个 .zip），
    // 所以先压到临时 zip，再改名成用户看到的 .livp 包。
    const packageZip: string = dir + '/' + item.id + '.package.zip';
    DownloadStore.removeFile(packageZip);
    try {
      const options: zlib.Options = { level: zlib.CompressLevel.COMPRESS_LEVEL_DEFAULT_COMPRESSION };
      await zlib.compressFiles([cover, tempMotion], packageZip, options);
      DownloadStore.removeFile(stillPath);
      fs.renameSync(packageZip, stillPath);
      DownloadStore.removeFile(tempStill);
      if (cover !== tempStill) { DownloadStore.removeFile(cover); }
      DownloadStore.removeFile(tempMotion);
    } catch (error) {
      DownloadStore.removeFile(packageZip);
      DownloadStore.removeFile(stillPath);
      DownloadStore.removeFile(tempMotion);
      if (cover !== tempStill) { DownloadStore.removeFile(cover); }
      DownloadStore.degradeLivePhoto(item, tempStill, extension, '实况照片合成失败，已保存静图');
    }
  }

  /** 动态或不支持的静图取首帧转 PNG，供 LIVP 解包和系统实况组件使用。 */
  private static async livePhotoCover(input: string, extension: string, output: string): Promise<string> {
    const header: Uint8Array | undefined = StillFrames.readHeader(input, 64 * 1024);
    const gif: boolean = header !== undefined && header.length >= 3
      && header[0] === 0x47 && header[1] === 0x49 && header[2] === 0x46;
    const animatedWebp: boolean = header !== undefined && MediaFormat.webpLooksAnimated(header);
    if (!gif && !animatedWebp && MediaFormat.STILL_EXTENSIONS.includes(extension)) { return input; }
    let source: image.ImageSource | undefined = undefined;
    let frame: image.PixelMap | undefined = undefined;
    let packer: image.ImagePacker | undefined = undefined;
    let file: fs.File | undefined = undefined;
    let completed: boolean = false;
    try {
      source = image.createImageSource(input);
      const info: image.ImageInfo = await source.getImageInfo();
      const size: PreviewSize = PreviewGeometry.decodeSize({ width: info.size.width, height: info.size.height },
        4096, 8000000);
      frame = await source.createPixelMap({ index: 0, desiredSize: { width: size.width, height: size.height } });
      packer = image.createImagePacker();
      file = fs.openSync(output, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      await packer.packToFile(frame, file.fd, { format: 'image/png', quality: 100 });
      fs.closeSync(file); file = undefined;
      completed = fs.statSync(output).size > 0;
      return completed ? output : '';
    } catch (error) {
      return '';
    } finally {
      if (file !== undefined) { try { fs.closeSync(file); } catch (error) {} }
      if (packer !== undefined) { try { await packer.release(); } catch (error) {} }
      if (frame !== undefined) { try { await frame.release(); } catch (error) {} }
      if (source !== undefined) { try { await source.release(); } catch (error) {} }
      if (!completed) { DownloadStore.removeFile(output); }
    }
  }

  /** 合成失败：把静图改回普通图片名字与类型，保留文件，只提示动态部分没拿到。 */
  private static degradeLivePhoto(item: DownloadItem, stillPath: string, extension: string,
    message: string): boolean {
    if (!DownloadStore.exists(stillPath)) { return false; }
    const dir: string = stillPath.substring(0, stillPath.lastIndexOf('/'));
    const name: string = DownloadStore.uniqueName(Naming.withExtension(item.name, extension), dir);
    const target: string = dir + '/' + name;
    // 改名失败时仍保留静图的真实路径，不能把记录指向不存在的目标文件。
    const savedPath: string = target === stillPath || DownloadStore.moveFile(stillPath, target)
      ? target : stillPath;
    if (!DownloadStore.exists(savedPath)) { return false; }
    item.kind = 'image';
    item.motionUrl = '';
    item.name = savedPath.substring(savedPath.lastIndexOf('/') + 1);
    item.path = savedPath;
    item.note = message;
    DownloadStore.setNotice(message, true);
    return true;
  }

  /** A process exit during live-photo packing can leave the still image under its temporary name. */
  private static recoverInterruptedLivePhoto(item: DownloadItem): boolean {
    if (item.kind !== 'livephoto' || item.motionUrl.length === 0 || DownloadStore.exists(item.path)) { return false; }
    const dir: string = item.path.substring(0, item.path.lastIndexOf('/'));
    const urlExtension: string = MediaFormat.extensionOf(item.url);
    const extension: string = urlExtension.length > 0 ? urlExtension : 'jpg';
    const tempStill: string = dir + '/' + item.id + '.still.' + extension;
    if (!DownloadStore.exists(tempStill)) { return false; }
    if (!DownloadStore.degradeLivePhoto(item, tempStill, extension, '实况照片合成中断，已恢复静图')) {
      return false;
    }
    item.stillPath = '';
    item.motionPath = '';
    item.auxSize = 0;
    try { item.size = fs.statSync(item.path).size; } catch (error) {}
    item.animated = StillFrames.isAnimatedFile(item.path);
    return true;
  }

  /** 下载一个附属文件（实况照片的动态部分）；失败只返回 false，不抛。 */
  private static async fetchFile(url: string, path: string, referer: string): Promise<boolean> {
    if (!canIUse('SystemCapability.Request.FileTransferAgent')) { return false; }
    try {
      const headers: Record<string, string> = {};
      headers['User-Agent'] = WebIdentity.userAgent();
      if (referer.startsWith('http')) { headers['Referer'] = referer; }
      const cookie: string = SiteSession.cookieFor(url);
      if (cookie.length > 0) { headers['Cookie'] = cookie; }
      // @SuppressWarnings syscap
      const config: request.agent.Config = {
        action: request.agent.Action.DOWNLOAD,
        url: url,
        saveas: path,
        mode: request.agent.Mode.BACKGROUND,
        overwrite: true,
        network: DownloadStore.wifiOnly ? request.agent.Network.WIFI : request.agent.Network.ANY,
        metered: true,
        gauge: false,
        headers: headers
      };
      // @SuppressWarnings syscap
      const task: request.agent.Task = await request.agent.create(DownloadStore.context, config);
      return await new Promise<boolean>((resolve: (value: boolean) => void): void => {
        let settled: boolean = false;
        let timer: number = -1;
        const done = (ok: boolean): void => {
          if (settled) { return; }
          settled = true;
          if (timer >= 0) { clearTimeout(timer); }
          if (canIUse('SystemCapability.Request.FileTransferAgent')) {
            try {
              // @SuppressWarnings syscap
              request.agent.remove(task.tid).catch((): void => {});
            } catch (error) { console.warn('Temporary download cleanup failed'); }
          }
          resolve(ok);
        };
        timer = setTimeout((): void => { done(false); }, 60000);
        task.on('completed', (): void => { done(true); });
        task.on('failed', (): void => { done(false); });
        task.start().catch((): void => { done(false); });
      });
    } catch (error) {
      return false;
    }
  }

  /** 实况照片解包结果的落地目录：按**记录 id** 而不是文件名，改名不会连累它。 */
  private static livePhotoDir(id: string): string {
    return DownloadStore.context.filesDir + '/livephotos/' + id;
  }

  /** 解包结果是否齐备（路径非空且文件真的还在）。 */
  private static livePhotoReady(item: DownloadItem): boolean {
    return item.stillPath.length > 0 && item.motionPath.length > 0
      && DownloadStore.exists(item.stillPath) && DownloadStore.exists(item.motionPath);
  }

  /**
   * 下载完成后的内容加工。
   *
   * - 普通图片：只判一次是不是动图（GIF / WebP 读文件头），图库据此决定画静止首帧；
   * - 实况照片包：解包成静图 + 视频。**解包失败不改变下载状态** —— 包本身已经完好落盘，
   *   用户仍能导出 / 分享这个文件，所以只记一句 `note`（预览页的提示）加一次 Toast，
   *   绝不把这一次下载判成失败（否则文件会被 discard 删掉，那才是真丢数据）。
   */
  private static async finishContent(item: DownloadItem): Promise<void> {
    if (item.kind === 'livephoto') {
      const content: LivePhotoContent = await LivePhoto.unpack(item.path, DownloadStore.livePhotoDir(item.id));
      if (content.ok) {
        item.stillPath = content.stillPath;
        item.motionPath = content.motionPath;
        item.auxSize = content.auxSize;
        const info: GalleryCoverInfo = await GalleryCoverInfo.read(content.stillPath);
        item.hdr = info.hdr; item.imageWidth = info.width; item.imageHeight = info.height;
        item.note = '';
        return;
      }
      item.stillPath = '';
      item.motionPath = '';
      item.auxSize = 0;
      item.hdr = false;
      item.imageWidth = 0; item.imageHeight = 0;
      item.note = content.message;
      DownloadStore.setNotice(content.message, true);
      return;
    }
    item.animated = StillFrames.isAnimatedFile(item.path);
    const info: GalleryCoverInfo = await GalleryCoverInfo.read(item.path);
    item.hdr = info.hdr; item.imageWidth = info.width; item.imageHeight = info.height;
  }

  /** Read old records in the background; failed or missing files remain square placeholders. */
  private static coverBackfillRunning: boolean = false;
  private static async backfillCoverSizes(): Promise<void> {
    if (DownloadStore.coverBackfillRunning) { return; }
    DownloadStore.coverBackfillRunning = true;
    try {
      let changed: number = 0;
      for (const item of DownloadStore.downloads.slice()) {
        if (!DownloadStore.initialized) { break; }
        if (item.status !== 'completed' || item.imageWidth > 0 && item.imageHeight > 0) { continue; }
        const path: string = item.kind === 'livephoto' ? item.stillPath : item.path;
        if (!DownloadStore.exists(path)) { continue; }
        const info: GalleryCoverInfo = await GalleryCoverInfo.read(path);
        if (!DownloadStore.downloads.includes(item) || item.status !== 'completed'
          || (item.kind === 'livephoto' ? item.stillPath : item.path) !== path) {
          continue;
        }
        if (info.width <= 0 || info.height <= 0) { continue; }
        item.imageWidth = info.width; item.imageHeight = info.height;
        changed++;
        if (changed >= 8) { DownloadStore.notify(); changed = 0; }
      }
      if (changed > 0) { DownloadStore.notify(); }
    } finally { DownloadStore.coverBackfillRunning = false; }
  }

  /**
   * 应用要退出时的收尾：取消排队中的相册投递，并把最后一次状态落盘。
   *
   * 相册投递是 800ms 防抖 + 一个系统确认框：如果用户在下完一张图之后立刻退出应用，
   * 这个定时器还挂着，`flushGallery` 会在**别的应用上面**弹一个系统框。
   * 进度路径的写盘是合并的（见 notifyProgress），最多还差不到 1 秒，这里补齐。
   */
  static shutdown(): void {
    DownloadStore.initialized = false;
    DownloadStore.setForeground(false);
    if (DownloadStore.completionTimer >= 0) {
      clearTimeout(DownloadStore.completionTimer);
      DownloadStore.completionTimer = -1;
    }
    // 排队中的相册投递由投递层自己收掉（否则它会在别的应用上面弹系统确认框）。
    DownloadStore.delivery.stop();
    if (DownloadStore.saveTimer >= 0) {
      clearTimeout(DownloadStore.saveTimer);
      DownloadStore.saveTimer = -1;
    }
    DownloadStore.save();
    DownloadStore.publishWidget();
  }

  /**
   * 记一次投递结果。
   *
   * 成功不吭声（用户自己选的目录，能看到文件就是最好的反馈）；首次确认就取消不算失败。
   * 后续批次取消时要如实展示已存/未存数量。部分完成或真失败都留两个落点：
   * 设置页那行的常驻说明，和一次 Toast —— 此刻用户多半还在任务页看进度，
   * 不弹一次的话他只会以为「下载成功了但目录里没有」。
   */
  static noteDelivery(outcome: ActionOutcome, where: string): void {
    if (outcome.ok || (outcome.cancelled === true && (outcome.savedCount ?? 0) === 0)) {
      // 清掉上一次的失败说明时得 notify 一次，否则设置页那行会一直挂着旧文案。
      if (DownloadStore.destinationProblem.length > 0) {
        DownloadStore.destinationProblem = '';
        DownloadStore.notify();
      }
      return;
    }
    if (where === '系统相册' && outcome.remainingCount !== undefined) {
      // 后续批次取消或部分失败也必须显示已存/未存数量，不能被普通的成功/取消分支吞掉。
      const detail: string = outcome.message + '；应用内文件已保留';
      DownloadStore.destinationProblem = detail;
      DownloadStore.setNotice(detail, true);
    } else {
      console.error('deliver to ' + where + ' failed');
      DownloadStore.destinationProblem = '上次存入' + where + '失败，已保留应用内文件';
      DownloadStore.setNotice('存入' + where + '失败，已保留应用内文件', true);
    }
    DownloadStore.notify();
  }

  static fail(item: DownloadItem, reason: string): void {
    if (item.status === 'cancelled' || item.status === 'completed') { return; }
    if (item.error.length === 0) { item.error = reason; }
    // 登录 / 防盗链失败会自动进入设置页的「网站登录」列表，用户可逐站保持或清除。
    if (failureKindOf(item.error) === 'auth' && item.sourcePage.startsWith('http')) {
      SiteSession.remember(item.sourcePage, Date.now());
    }
    DownloadStore.active.delete(item.id);
    DownloadStore.progressSamples.delete(item.id);
    // 断网 / 超时类失败先自动重试一次；HTTP 4xx 与写盘错误不重试，交给界面给出口。
    if (DownloadRetryPolicy.automatic(item)) {
      item.attempts = 1;
      DownloadRetryPolicy.reset(item);
      item.recoveryMessage = '网络中断，正在第 2 次尝试';
      DownloadStore.removeFile(item.path);
      DownloadStore.notify();
      DownloadStore.pump();
      return;
    }
    if (item.missingRecovery) {
      item.status = 'completed';
      item.missingRecovery = false;
      item.recoveryMessage = '重新下载失败：' + item.error;
    } else {
      item.status = 'failed';
    }
    item.waitReason = '';
    DownloadStore.notify();
    DownloadStore.checkBatch(item.batchId);
    DownloadStore.pump();
    DownloadStore.discard(item);
  }

  static async discard(item: DownloadItem): Promise<void> {
    const taskId: string = item.taskId;
    // 先清理旧文件；等待系统移除任务期间，用户可能已经点击重试并开始写同一路径。
    DownloadStore.removeFile(item.path);
    if (taskId.length > 0) {
      if (canIUse('SystemCapability.Request.FileTransferAgent')) {
        try {
          // @SuppressWarnings syscap
          await request.agent.remove(taskId);
        } catch (error) {}
      }
      if (item.taskId === taskId) { item.taskId = ''; }
    }
  }

  static async cancel(item: DownloadItem): Promise<void> {
    if (DownloadStore.cancelRequests.has(item.id) || item.status === 'cancelled'
      || item.status === 'completed') { return; }
    const restoringMissing: boolean = item.missingRecovery;
    const task: request.agent.Task | undefined = DownloadStore.active.get(item.id);
    const taskId: string = item.taskId;
    DownloadStore.cancelRequests.add(item.id);
    item.status = 'cancelled';
    item.waitReason = '';
    DownloadStore.active.delete(item.id);
    DownloadStore.progressSamples.delete(item.id);
    try {
      if (task !== undefined) { try { await task.stop(); } catch (error) {} }
      if (canIUse('SystemCapability.Request.FileTransferAgent')) {
        if (taskId.length > 0) {
          try {
            // @SuppressWarnings syscap
            await request.agent.remove(taskId);
          } catch (error) {}
        }
      }
      if (item.status === 'cancelled' && item.taskId === taskId) {
        DownloadStore.removeFile(item.path);
        item.taskId = '';
      }
      if (restoringMissing && item.status === 'cancelled') {
        item.status = 'completed';
        item.missingRecovery = false;
        item.recoveryMessage = '重新下载已取消';
      }
    } finally {
      DownloadStore.cancelRequests.delete(item.id);
    }
    DownloadStore.notify();
    DownloadStore.checkBatch(item.batchId);
    DownloadStore.pump();
  }

  static async pause(item: DownloadItem): Promise<boolean> {
    if (item.status !== 'running') { return false; }
    const task: request.agent.Task | undefined = DownloadStore.active.get(item.id);
    if (task === undefined) { return false; }
    DownloadStore.pauseRequests.add(item.id);
    try {
      // @SuppressWarnings syscap
      await task.pause();
      if (item.status !== 'running' && item.status !== 'waiting' && item.status !== 'paused') { return false; }
      item.status = 'paused';
      item.speedBps = 0;
      item.etaSeconds = 0;
      DownloadStore.progressSamples.delete(item.id);
      DownloadStore.notify();
      return true;
    } catch (error) {
      return false;
    } finally {
      DownloadStore.pauseRequests.delete(item.id);
    }
  }

  static async resume(item: DownloadItem): Promise<boolean> {
    if (item.status !== 'paused' || DownloadStore.resumeRequests.has(item.id)) { return false; }
    const task: request.agent.Task | undefined = DownloadStore.active.get(item.id);
    if (task === undefined) { return false; }
    DownloadStore.resumeRequests.add(item.id);
    item.recoveryMessage = '正在确认继续位置';
    DownloadStore.notify();
    try {
      // @SuppressWarnings syscap
      await task.resume();
      if (!DownloadStore.acceptsAgentEvent(item, task.tid)) { return ['completed'].includes(item.status); }
      if (item.status === 'paused') { item.status = 'running'; }
      item.speedBps = 0;
      item.etaSeconds = 0;
      DownloadStore.progressSamples.delete(item.id);
      DownloadStore.notify();
      return true;
    } catch (error) {
      if (item.status === 'paused') { item.recoveryMessage = '继续失败，已保留暂停状态'; DownloadStore.notify(); }
      return false;
    } finally {
      DownloadStore.resumeRequests.delete(item.id);
    }
  }

  /** 重试只重置失败或已取消的任务；批次中的成功成员必须保持原样。 */
  static prepareRetry(item: DownloadItem): boolean {
    return DownloadRetryPolicy.prepare(item);
  }

  static retry(item: DownloadItem): boolean {
    if (DownloadStore.cancelRequests.has(item.id) || !DownloadStore.prepareRetry(item)) { return false; }
    DownloadStore.removeFile(item.path);
    const batch: BatchItem | undefined = DownloadStore.batches.find((entry: BatchItem): boolean => entry.id === item.batchId);
    if (batch !== undefined) { batch.status = 'downloading'; batch.error = ''; }
    DownloadStore.notify();
    DownloadStore.pump();
    return true;
  }

  /** Restore a missing app-local original into its existing library record. */
  static recoverMissing(item: DownloadItem): string {
    if (!DownloadStore.downloads.includes(item) || item.status !== 'completed'
      || DownloadStore.exists(item.path)) { return 'unavailable'; }
    if (item.origin !== 'download' || item.url.length === 0) { return 'missing_source'; }
    const active: boolean = DownloadStore.downloads.some((entry: DownloadItem): boolean =>
      entry !== item && entry.origin === 'download' && entry.url === item.url && entry.kind === item.kind
        && ['queued', 'waiting', 'running', 'paused', 'starting'].includes(entry.status));
    if (active) { return 'active_source'; }
    item.missingRecovery = true;
    item.status = 'queued';
    item.processed = 0;
    item.total = 0;
    item.speedBps = 0;
    item.etaSeconds = 0;
    item.attempts = 0;
    item.error = '';
    item.waitReason = '';
    item.taskId = '';
    item.recoveryMessage = '重新下载中';
    DownloadStore.notify();
    DownloadStore.pump();
    return 'started';
  }

  /**
   * 仅 Wi-Fi 任务在等网络时，改成「本次用移动网络」重新下载。
   *
   * 系统下载参数在 create() 时定死，不能就地换网；只能停掉旧任务、清空已接收字节后
   * 按新策略重新创建请求。界面必须如实说明会从头开始，这里不做断点续传的承诺。
   */
  static async retryOnMobile(item: DownloadItem): Promise<boolean> {
    if (DownloadStore.cancelRequests.has(item.id)
      || (item.status !== 'waiting' && item.status !== 'paused')) { return false; }
    const task: request.agent.Task | undefined = DownloadStore.active.get(item.id);
    const taskId: string = item.taskId;
    DownloadStore.cancelRequests.add(item.id);
    item.forceAnyNetwork = true;
    item.waitReason = '';
    item.status = 'queued';
    item.processed = 0;
    item.total = 0;
    item.error = '';
    item.recoveryMessage = '';
    item.speedBps = 0;
    item.etaSeconds = 0;
    item.taskId = '';
    DownloadStore.active.delete(item.id);
    DownloadStore.progressSamples.delete(item.id);
    DownloadStore.removeFile(item.path);
    DownloadStore.notify();
    try {
      if (task !== undefined) { try { await task.stop(); } catch (error) {} }
      if (canIUse('SystemCapability.Request.FileTransferAgent') && taskId.length > 0) {
        try {
          // @SuppressWarnings syscap
          await request.agent.remove(taskId);
        } catch (error) {}
      }
    } finally {
      DownloadStore.cancelRequests.delete(item.id);
    }
    DownloadStore.pump();
    return true;
  }

  /**
   * Retry a failed batch: re-queue its failed members, and if there are none
   * left to fetch the batch is only re-packed (a compress failure leaves every
   * member completed). Members keep their staging paths, so a retry that
   * succeeds still packs into the same archive.
   */
  static retryBatch(batchId: string): boolean {
    const batch: BatchItem | undefined = DownloadStore.batches.find((entry: BatchItem): boolean => entry.id === batchId);
    if (batch === undefined || DownloadStore.downloads.some((item: DownloadItem): boolean =>
      item.batchId === batchId && DownloadStore.cancelRequests.has(item.id))) { return false; }
    for (const item of DownloadStore.downloads) {
      if (item.batchId !== batchId) { continue; }
      if (!DownloadStore.prepareRetry(item)) { continue; }
      DownloadStore.removeFile(item.path);
    }
    batch.status = 'downloading'; batch.error = '';
    DownloadStore.notify();
    DownloadStore.pump();
    DownloadStore.checkBatch(batchId);
    return true;
  }

  /**
   * Give up on a batch and hand its images back to the task list.
   *
   * Every member is re-homed: its path moves out of the batch's staging
   * directory into the normal image directory and its batchId is cleared, so a
   * released task behaves exactly like a plain one. Without that, a retried
   * member would download into a staging directory that cleanStaging() is free
   * to delete, and the record would end up pointing at a missing file.
   */
  static dismissBatch(batchId: string): void {
    const batch: BatchItem | undefined = DownloadStore.batches.find((entry: BatchItem): boolean => entry.id === batchId);
    if (batch === undefined) { return; }
    for (const item of DownloadStore.downloads) {
      if (item.batchId !== batchId) { continue; }
      const imagesDir: string = DownloadStore.context.filesDir + '/images'
        + (item.collectionFolder.length > 0 ? '/' + item.collectionFolder : '');
      DownloadStore.ensureDirectory(imagesDir);
      item.batchId = '';
      const name: string = DownloadStore.uniqueName(item.name, imagesDir);
      const target: string = imagesDir + '/' + name;
      if (DownloadStore.exists(item.path) && DownloadStore.moveFile(item.path, target)) {
        item.name = name;
        item.path = target;
      } else {
        // 暂存文件已经不在（被删掉）或搬不过来：**不能**把 path 改成不存在的目标路径，
        // 否则它回到任务页会以「已完成」的样子出现，点开却是坏图。判成失败，原因说清楚。
        item.status = 'failed';
        item.error = '暂存文件已丢失，无法恢复到图片列表';
      }
    }
    DownloadStore.batches = DownloadStore.batches.filter((entry: BatchItem): boolean => entry.id !== batchId);
    DownloadStore.removeDirectory(DownloadStore.context.filesDir + '/staging/' + batchId);
    DownloadStore.notify();
    DownloadStore.pump();
  }

  static async recover(): Promise<void> {
    try { await EditJournal.recover(DownloadStore.context.filesDir, DownloadStore.downloads); }
    catch (error) { console.error('recover edited copies failed'); }
    // 先处理上次进程留下的 packing。若放在逐项恢复之后，第二项的 complete()
    // 可能已启动本进程的压缩；这里再把 packing 改回 downloading 会并发压同一路径。
    for (const batch of DownloadStore.batches) {
      if (batch.status !== 'packing') { continue; }
      const partialPath: string = DownloadStore.context.filesDir + '/archives/'
        + (batch.collectionFolder.length > 0 ? batch.collectionFolder + '/' : '') + batch.name;
      DownloadStore.removeFile(partialPath + '.' + batch.id + '.partial.zip');
      DownloadStore.removeFile(partialPath + '.partial.zip');
      if (!DownloadStore.zips.some((item: ZipItem): boolean => item.path === partialPath)) {
        DownloadStore.removeFile(partialPath);
      }
      batch.status = 'downloading';
    }
    for (const item of DownloadStore.downloads) {
      if (item.status === 'queued') { continue; }
      if (item.status !== 'running' && item.status !== 'starting'
        && item.status !== 'waiting' && item.status !== 'paused') { continue; }
      if (item.taskId.length === 0) { item.status = 'queued'; continue; }
      if (canIUse('SystemCapability.Request.FileTransferAgent')) {
        try {
          // @SuppressWarnings syscap
          const info: request.agent.TaskInfo = await request.agent.show(item.taskId);
          // @SuppressWarnings syscap
          if (info.progress.state === request.agent.State.COMPLETED) { await DownloadStore.complete(item); continue; }
          // @SuppressWarnings syscap
          if (info.progress.state === request.agent.State.FAILED || info.progress.state === request.agent.State.STOPPED) {
            DownloadStore.fail(item, '任务中断，请重试'); continue;
          }
          // @SuppressWarnings syscap
          const task: request.agent.Task = await request.agent.getTask(DownloadStore.context, item.taskId);
          DownloadStore.attach(item, task);
          item.processed = info.progress.processed;
          item.total = info.progress.sizes.length > 0 ? info.progress.sizes[0] : 0;
          // @SuppressWarnings syscap
          if (info.progress.state === request.agent.State.WAITING
            || info.progress.state === request.agent.State.PAUSED) {
            item.status = item.status === 'paused' ? 'paused' : 'waiting';
          } else {
            item.status = 'running';
          }
        } catch (error) {
          DownloadStore.fail(item, '无法恢复任务，请重试');
        }
      } else {
        item.status = 'queued'; item.taskId = '';
      }
    }
    for (const batch of DownloadStore.batches) {
      DownloadStore.checkBatch(batch.id);
    }
    await DownloadStore.restoreContent();
    DownloadStore.notify();
    DownloadStore.pump();
    DownloadStore.backfillCoverSizes().catch((): void => {});
  }

  /** 系统 WAITING 可能没有字节进度回调；前台定时核对状态，后台仍由系统下载服务负责。 */
  static setForeground(value: boolean): void {
    DownloadStore.foreground = value;
    DownloadStore.delivery.setForeground(value);
    if (DownloadStore.refreshTimer >= 0) { clearInterval(DownloadStore.refreshTimer); }
    DownloadStore.refreshTimer = -1;
    if (!value || !DownloadStore.initialized) { return; }
    DownloadStore.refreshAgentStates();
    DownloadStore.refreshTimer = setInterval((): void => { DownloadStore.refreshAgentStates(); }, 3000);
  }

  static async refreshAgentStates(): Promise<void> {
    if (canIUse('SystemCapability.Request.FileTransferAgent')) {
      if (DownloadStore.refreshing || DownloadStore.recovering || !DownloadStore.initialized) { return; }
      DownloadStore.refreshing = true;
      try {
        for (const item of DownloadStore.downloads) {
          if (!DownloadStore.foreground || !DownloadStore.initialized) { break; }
          const sample: ProgressSample | undefined = DownloadStore.progressSamples.get(item.id);
          if (item.status === 'running' && item.speedBps > 0 &&
            (sample === undefined || Date.now() - sample.at > 5000)) {
            item.speedBps = 0;
            item.etaSeconds = 0;
            DownloadStore.progressSamples.delete(item.id);
            DownloadStore.emit('progress');
          }
          const taskId: string = item.taskId;
          if (!DownloadStore.acceptsAgentEvent(item, taskId)
            || DownloadStore.pauseRequests.has(item.id) || DownloadStore.resumeRequests.has(item.id)) { continue; }
          try {
            // @SuppressWarnings syscap
            const info: request.agent.TaskInfo = await request.agent.show(taskId);
            if (!DownloadStore.acceptsAgentEvent(item, taskId)
              || DownloadStore.pauseRequests.has(item.id) || DownloadStore.resumeRequests.has(item.id)) { continue; }
            // @SuppressWarnings syscap
            const failed = info.progress.state === request.agent.State.FAILED ||
              info.progress.state === request.agent.State.STOPPED;
            // @SuppressWarnings syscap
            if (info.progress.state === request.agent.State.COMPLETED) {
              await DownloadStore.complete(item);
            } else if (failed) {
              DownloadStore.fail(item, '任务中断，请重试');
            } else {
              const status: string = DownloadStore.agentStatus(item.status, info.progress.state, false);
              if (status !== item.status) {
                item.status = status;
                item.processed = info.progress.processed;
                item.total = info.progress.sizes.length > 0 ? info.progress.sizes[0] : 0;
                item.speedBps = 0;
                item.etaSeconds = 0;
                DownloadStore.progressSamples.delete(item.id);
                DownloadStore.notify();
              }
            }
          } catch (error) {
            // 查询失败不代表下载失败；保留已有任务，下一次查询继续核对。
          }
        }
      } finally {
        DownloadStore.refreshing = false;
      }
    }
  }

  static retryDelivery(item: DownloadItem): void {
    if (item.status !== 'completed' || item.receipt.status === 'pending'
      || item.receipt.status === 'saved' || !DownloadStore.exists(item.path)) { return; }
    if (item.receipt.target !== 'gallery' && item.receipt.target !== 'custom') { return; }
    // Reauthorizing the original directory can repair access; a new default must not redirect this task.
    DownloadStore.delivery.deliver(item, true);
  }

  static saveToGallery(item: DownloadItem, anotherCopy: boolean = false): void {
    if (item.status !== 'completed' || !DownloadStore.exists(item.path)) { return; }
    if (item.receipt.status === 'pending') { return; }
    if (!anotherCopy && item.receipt.target === 'gallery' && item.receipt.status === 'saved') {
      DownloadStore.setNotice('这张图片已另存到系统相册');
      DownloadStore.notify();
      return;
    }
    if (anotherCopy || item.receipt.target !== 'gallery') { item.receipt.parts = []; }
    item.receipt.target = 'gallery';
    item.receipt.folderUri = '';
    DownloadStore.delivery.deliver(item, true);
  }

  static retryArchiveDelivery(item: ZipItem): void {
    if (item.receipt.status === 'pending' || item.receipt.status === 'saved'
      || item.receipt.target !== 'custom' || !DownloadStore.exists(item.path)) { return; }
    DownloadStore.delivery.deliverArchive(item, true);
  }

  /**
   * 启动时的内容补课。
   *
   * 两条记录可能缺加工结果：上一次进程在解包途中被杀（实况照片只剩原始包），
   * 以及老版本写下的记录（没有 `animated` 字段）。这里补一次，补不回来也只留 `note`，
   * 不影响启动。
   */
  private static async restoreContent(): Promise<void> {
    for (const item of DownloadStore.downloads) {
      if (item.status !== 'completed') { continue; }
      try {
        if (item.kind === 'livephoto') {
          if (DownloadStore.recoverInterruptedLivePhoto(item)) { continue; }
          if (!DownloadStore.exists(item.path)) { continue; }
          if (DownloadStore.livePhotoReady(item)) { continue; }
          // 上一次可能是「包不合法」那种永久失败：note 非空表示已经判定过结论，包也还在，
          // 就不必每次启动都重解一遍。
          if (item.note.length > 0) { continue; }
          await DownloadStore.finishContent(item);
          continue;
        }
        if (!DownloadStore.exists(item.path)) { continue; }
        item.animated = StillFrames.isAnimatedFile(item.path);
      } catch (error) {
        item.note = '内容处理失败，已保留原文件';
        DownloadStore.setNotice(item.note, true);
        console.error('restore content failed');
      }
    }
  }

  static checkBatch(batchId: string): void {
    if (batchId.length === 0) { return; }
    const batch: BatchItem | undefined = DownloadStore.batches.find((entry: BatchItem): boolean => entry.id === batchId);
    if (batch === undefined || batch.status === 'completed' || batch.status === 'packing'
      || batch.status === 'failed'
      || DownloadStore.packingBatches.has(batchId)) { return; }
    const members: DownloadItem[] = DownloadStore.downloads.filter((item: DownloadItem): boolean => item.batchId === batchId);
    if (members.some((item: DownloadItem): boolean => item.status === 'queued' || item.status === 'running'
      || item.status === 'starting' || item.status === 'waiting' || item.status === 'paused')) { return; }
    const successful: DownloadItem[] = members.filter((item: DownloadItem): boolean => item.status === 'completed' && fs.accessSync(item.path));
    if (successful.length === 0) { batch.status = 'failed'; batch.error = '没有成功下载的图片'; DownloadStore.notify(); return; }
    batch.status = 'packing';
    DownloadStore.packingBatches.add(batchId);
    DownloadStore.notify();
    DownloadStore.pack(batch, successful, members.length - successful.length);
  }

  static async pack(batch: BatchItem, members: DownloadItem[], failedCount: number): Promise<void> {
    const archivesDir: string = DownloadStore.context.filesDir + '/archives'
      + (batch.collectionFolder.length > 0 ? '/' + batch.collectionFolder : '');
    DownloadStore.ensureDirectory(archivesDir);
    const name: string = DownloadStore.uniqueName(batch.name, archivesDir);
    const path: string = archivesDir + '/' + name;
    // zlib 会为不以 .zip 结尾的输出路径自行追加扩展名；临时名也必须以 .zip 结尾。
    const tempPath: string = path + '.' + batch.id + '.partial.zip';
    const paths: string[] = members.map((item: DownloadItem): string => item.path);
    const options: zlib.Options = { level: zlib.CompressLevel.COMPRESS_LEVEL_DEFAULT_COMPRESSION };
    try {
      DownloadStore.removeFile(tempPath);
      await zlib.compressFiles(paths, tempPath, options);
      fs.renameSync(tempPath, path);
      const archive: ZipItem = new ZipItem();
      archive.id = DownloadStore.nextId(); archive.name = name; archive.path = path;
      archive.batchId = batch.id; archive.imageCount = members.length;
      archive.collectionId = batch.collectionId;
      archive.collectionName = batch.collectionName;
      archive.collectionFolder = batch.collectionFolder;
      archive.receipt = ReceiptWire.restore(ReceiptWire.from(batch.receipt));
      archive.failedCount = failedCount; archive.createdAt = Date.now();
      try { archive.size = fs.statSync(path).size; } catch (error) { archive.size = 0; }
      // keep a few source URLs so the list can draw a stacked thumbnail; the
      // packed image files themselves are deleted right below
      archive.thumbs = members.slice(0, 3).map((item: DownloadItem): string => item.url);
      DownloadStore.zips.unshift(archive);
      batch.status = 'completed'; batch.name = name;
      // Use the batch's confirmed target (ZIPs stay local when the chosen target is the album).
      DownloadStore.delivery.deliverArchive(archive);
      // The batch has become an archive, so it leaves 任务 for 打包 — this
      // mirrors the prototype, which drops the batch once it has packed. Its
      // leftover members (the failed ones) go with it; the archive's
      // failedCount is the record of them. Keeping either behind would strand
      // a card that can never progress, since packing deletes the completed
      // members and the counts would then read as "0/0 下载中".
      for (const member of DownloadStore.downloads.filter((item: DownloadItem): boolean =>
        item.batchId === batch.id)) {
        DownloadStore.removeFile(member.path);
      }
      DownloadStore.downloads = DownloadStore.downloads.filter((item: DownloadItem): boolean =>
        item.batchId !== batch.id);
      DownloadStore.batches = DownloadStore.batches.filter((item: BatchItem): boolean => item.id !== batch.id);
      DownloadStore.removeDirectory(DownloadStore.context.filesDir + '/staging/' + batch.id);
    } catch (error) {
      batch.status = 'failed'; batch.error = '压缩失败：' + String(error);
      DownloadStore.removeFile(tempPath);
      DownloadStore.removeFile(path);
    } finally {
      DownloadStore.packingBatches.delete(batch.id);
    }
    DownloadStore.notify();
  }

  static renameDownload(item: DownloadItem, raw: string): boolean {
    if (item.status !== 'completed') { return false; }
    const extension: string = item.name.substring(item.name.lastIndexOf('.') + 1);
    const name: string = Naming.withExtension(raw, extension);
    const dir: string = item.path.substring(0, item.path.lastIndexOf('/'));
    const destination: string = dir + '/' + name;
    const previousPath: string = item.path;
    if (destination !== item.path && DownloadStore.exists(destination)) { return false; }
    // 移动失败就不提交新名字：记录必须一直指着真实存在的那个文件。
    if (destination !== item.path && !DownloadStore.moveFile(item.path, destination)) { return false; }
    item.name = name; item.path = destination;
    if (destination !== previousPath) {
      // Queue relocation before notify triggers the gallery's reconciliation.
      LIBRARY_CATALOG.relocate(item.id, previousPath, destination).catch((): void => {});
    }
    DownloadStore.notify();
    return true;
  }

  static renameZip(item: ZipItem, raw: string): boolean {
    let name: string = Naming.clean(raw, item.name);
    if (!name.toLowerCase().endsWith('.zip')) { name += '.zip'; }
    const directory: string = item.path.substring(0, item.path.lastIndexOf('/'));
    const destination: string = directory + '/' + name;
    if (destination !== item.path && DownloadStore.exists(destination)) { return false; }
    if (destination !== item.path && !DownloadStore.moveFile(item.path, destination)) { return false; }
    item.name = name; item.path = destination;
    DownloadStore.notify();
    return true;
  }

  static deleteDownload(item: DownloadItem): boolean {
    if (!DownloadStore.removeFileChecked(item.path)) { return false; }
    DownloadStore.removeEmptyCollectionDir(item.path, item.collectionFolder);
    // 实况照片的解包目录与两份缓存都要一起收掉，否则删了记录还占着空间。
    LivePhoto.removeTree(DownloadStore.livePhotoDir(item.id));
    StillFrames.forget(item.path);
    StillFrames.forget(item.stillPath);
    DownloadStore.downloads = DownloadStore.downloads.filter((entry: DownloadItem): boolean => entry.id !== item.id);
    DownloadStore.pruneCollections();
    DownloadStore.notify();
    return true;
  }

  /** Remove a settled card from Tasks without deleting the source record or file. */
  static hideTask(item: DownloadItem): boolean {
    const current: DownloadItem | undefined = DownloadStore.downloads.find((entry: DownloadItem): boolean =>
      entry.id === item.id && entry.origin === 'download');
    if (current === undefined || !['completed', 'failed', 'cancelled'].includes(current.status)) { return false; }
    current.taskHidden = true;
    DownloadStore.notify();
    return true;
  }

  /** Keep failures visible for retry; completed assets remain in the library. */
  static hideFinishedTasks(collectionId: string = '*'): number {
    let changed: number = 0;
    for (const item of DownloadStore.downloads) {
      if (item.origin !== 'download' || item.taskHidden || item.batchId.length > 0 ||
        (collectionId !== '*' && item.collectionId !== collectionId) ||
        (item.status !== 'completed' && item.status !== 'cancelled')) { continue; }
      item.taskHidden = true;
      changed++;
    }
    if (changed > 0) { DownloadStore.notify(); }
    return changed;
  }

  /**
   * 把已结束的任务卡全部移出任务页，记录与文件都留着。
   *
   * 图库页直接读 `downloads`、不按 `taskHidden` 过滤，所以这里只翻标记就够了：
   * 图片、压缩包、占用统计都还在，随时能在图库查看或删除。进行中的任务不动 ——
   * 用户还在看进度，把它藏起来只会以为任务丢了。批次成员由批次卡代表，也不单独处理。
   */
  static hideAllTasks(): number {
    let changed: number = 0;
    for (const item of DownloadStore.downloads) {
      if (item.origin !== 'download' || item.taskHidden || item.batchId.length > 0) { continue; }
      if (item.status !== 'completed' && item.status !== 'cancelled' && item.status !== 'failed') { continue; }
      item.taskHidden = true;
      changed++;
    }
    if (changed > 0) { DownloadStore.notify(); }
    return changed;
  }

  static deleteZip(item: ZipItem): boolean {
    if (!DownloadStore.removeFileChecked(item.path)) { return false; }
    DownloadStore.removeEmptyCollectionDir(item.path, item.collectionFolder);
    DownloadStore.zips = DownloadStore.zips.filter((entry: ZipItem): boolean => entry.id !== item.id);
    DownloadStore.pruneCollections();
    DownloadStore.notify();
    return true;
  }

  /** Gallery deletion is reversible; the task-page clear action still uses clearAll(). */
  static trashDownload(item: DownloadItem): boolean {
    if (item.status !== 'completed') { return false; }
    // 文件已经不在磁盘（外部清理、旧版本目录误删）：没有内容可恢复，直接移出记录，
    // 否则图库里会留下永远删不掉的「文件缺失」条目。
    if (!DownloadStore.exists(item.path)) {
      const priorCollections: CollectionRecord[] = DownloadStore.collections.slice();
      DownloadStore.downloads = DownloadStore.downloads.filter((value: DownloadItem): boolean => value.id !== item.id);
      DownloadStore.pruneCollections();
      StillFrames.forget(item.path); StillFrames.forget(item.stillPath);
      if (!DownloadStore.notify()) {
        DownloadStore.downloads.unshift(item);
        DownloadStore.collections = priorCollections;
        DownloadStore.notify();
        return false;
      }
      return true;
    }
    if (LIBRARY_CATALOG.loading || LIBRARY_CATALOG.loadError.length > 0) { return false; }
    const state: SavedState = new SavedState(); state.downloads = [item];
    const entry: TrashEntry = new TrashEntry();
    entry.id = item.id; entry.kind = 'image'; entry.name = item.name;
    entry.deletedAt = Date.now(); entry.bytes = item.size + item.auxSize;
    entry.snapshot = StoreState.serialize(state); entry.meta = LIBRARY_CATALOG.getMeta(item.id);
    entry.previewOriginal = item.kind === 'livephoto' ? item.stillPath : item.path;
    entry.originals = [item.path];
    if (item.kind === 'livephoto' && DownloadStore.exists(DownloadStore.livePhotoDir(item.id))) {
      entry.originals.push(DownloadStore.livePhotoDir(item.id));
    }
    if (!TRASH_STORE.move(entry)) { return false; }
    const priorCollections: CollectionRecord[] = DownloadStore.collections.slice();
    DownloadStore.downloads = DownloadStore.downloads.filter((value: DownloadItem): boolean => value.id !== item.id);
    DownloadStore.removeEmptyCollectionDir(item.path, item.collectionFolder);
    DownloadStore.pruneCollections();
    StillFrames.forget(item.path); StillFrames.forget(item.stillPath);
    if (!DownloadStore.notify()) {
      DownloadStore.downloads.unshift(item);
      DownloadStore.collections = priorCollections;
      TRASH_STORE.rollbackPending(entry);
      DownloadStore.notify();
      return false;
    }
    return true;
  }

  static trashZip(item: ZipItem): boolean {
    if (!DownloadStore.exists(item.path)) { return false; }
    const state: SavedState = new SavedState(); state.zips = [item];
    const entry: TrashEntry = new TrashEntry();
    entry.id = item.id; entry.kind = 'zip'; entry.name = item.name;
    entry.deletedAt = Date.now(); entry.bytes = item.size;
    entry.snapshot = StoreState.serialize(state); entry.originals = [item.path];
    if (!TRASH_STORE.move(entry)) { return false; }
    const priorCollections: CollectionRecord[] = DownloadStore.collections.slice();
    DownloadStore.zips = DownloadStore.zips.filter((value: ZipItem): boolean => value.id !== item.id);
    DownloadStore.removeEmptyCollectionDir(item.path, item.collectionFolder);
    DownloadStore.pruneCollections();
    if (!DownloadStore.notify()) {
      DownloadStore.zips.unshift(item);
      DownloadStore.collections = priorCollections;
      TRASH_STORE.rollbackPending(entry);
      DownloadStore.notify();
      return false;
    }
    return true;
  }

  static async restoreTrash(id: string): Promise<boolean> {
    const entry: TrashEntry | undefined = TRASH_STORE.get(id);
    if (entry === undefined) { return false; }
    const normalImage: boolean = DownloadStore.downloads.some((item: DownloadItem): boolean => item.id === id);
    const normalZip: boolean = DownloadStore.zips.some((zip: ZipItem): boolean => zip.id === id);
    if (normalImage || normalZip) {
      if (entry.restoreTargets.length === 0 || (entry.kind === 'image' && !normalImage)
        || (entry.kind === 'zip' && !normalZip)) { return false; }
      if (normalImage) { await LIBRARY_CATALOG.restoreMetaSnapshot(id, entry.meta ?? new LibraryMeta()); }
      TRASH_STORE.finish(id);
      return true;
    }
    const state: SavedState = StoreState.normalized(StoreState.parse(entry.snapshot) ?? new SavedState());
    if ((entry.kind === 'image' && state.downloads.length !== 1)
      || (entry.kind === 'zip' && state.zips.length !== 1)) { return false; }
    const paths: string[] | undefined = TRASH_STORE.restoreFiles(entry);
    if (paths === undefined) { return false; }
    if (entry.kind === 'image' && state.downloads.length === 1) {
      const item: DownloadItem = state.downloads[0];
      item.path = paths[0]; item.name = paths[0].substring(paths[0].lastIndexOf('/') + 1);
      if (paths.length > 1) {
        item.stillPath = item.stillPath.replace(entry.originals[1], paths[1]);
        item.motionPath = item.motionPath.replace(entry.originals[1], paths[1]);
      }
      DownloadStore.downloads.unshift(item);
      if (!DownloadStore.notify()) {
        DownloadStore.downloads = DownloadStore.downloads.filter((value: DownloadItem): boolean => value.id !== id);
        TRASH_STORE.rollbackRestore(entry); DownloadStore.notify(); return false;
      }
      await LIBRARY_CATALOG.restoreMetaSnapshot(id, entry.meta ?? new LibraryMeta());
    } else if (entry.kind === 'zip' && state.zips.length === 1) {
      const zip: ZipItem = state.zips[0];
      zip.path = paths[0]; zip.name = paths[0].substring(paths[0].lastIndexOf('/') + 1);
      DownloadStore.zips.unshift(zip);
      if (!DownloadStore.notify()) {
        DownloadStore.zips = DownloadStore.zips.filter((value: ZipItem): boolean => value.id !== id);
        TRASH_STORE.rollbackRestore(entry); DownloadStore.notify(); return false;
      }
    } else { return false; }
    TRASH_STORE.finish(id);
    return true;
  }

  static purgeTrash(id: string): boolean { return TRASH_STORE.purge(id); }
}
