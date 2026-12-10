import { BatchItem, CollectionRecord, DownloadItem, orBoolean, orNumber, orString, SavedState, ZipItem } from '../model/Models';
import { BROWSER_USER_AGENTS, MATERIAL_LEVELS, normalizeEditQuality, normalizeLocation, normalizeQuality } from '../model/SettingsOptions';
import { ReceiptWire } from '../model/SaveReceipt';

/**
 * 落盘状态的编解码（**持久化层**）。
 *
 * 这两个动作原来长在 `service/DownloadStore.ets` 的 `adopt()` 里，一共五十多行「逐字段给默认值」
 * 的代码，和下载队列、文件系统操作混在同一个静态类中；而且它只被 `initialize()` 调用，
 * 而 `initialize` 需要 `UIAbilityContext` —— 也就是说「读到一个老版本 / 脏的状态文件会怎样」
 * 这条路径**没法写单测**。
 *
 * 拆出来之后：
 * - `parse(raw)`：纯 JSON 解析，坏了返回 `undefined`（调用方决定怎么兜）；
 * - `normalized(state)`：把任意来源的状态整成「字段齐全 + 真实模型实例 + 取值归一」；
 * - 两者都不碰 `DownloadStore` 的静态字段，所以可以单独喂字符串测（见 ohosTest 里的
 *   `StoreState` 那几组用例）。
 *
 * 为什么要把普通对象重新实例化成模型：界面用 `@ObjectLink` 绑它们，而 `@ObjectLink` 只认
 * `@Observed` 实例 —— `JSON.parse` 出来的裸对象绑不上，进度和选中都不会刷新。
 */
/**
 * 落盘的**线格式**：一整套普通类（**没有任何装饰器**）。
 *
 * 为什么要有这一层、而不是直接 `JSON.stringify(SavedState)`：
 * `@ObservedV2` 的实例是观察代理，`@Trace` 字段在代理上**不是普通可枚举属性** ——
 * 真机实测，直接 stringify 会把字段名写成 `__ob_` 前缀：
 *
 * ```json
 * {"__ob_id":"...","__ob_name":"still_color.jpg","__ob_size":10138}   // ← 写进文件的真实内容
 * ```
 *
 * 而读侧 `normalized()` 读的是 `id` / `name` / `size`，于是记录会在下次启动时**静默变成空白**
 * （名字空、大小 0）。这一层显式线格式让「写出去的名字」由我们自己定，不依赖框架代理的实现细节。
 *
 * 同理**不要**用 `UIUtils.getTarget()` 去解代理：那是 `@kit.ArkUI` 的界面 API，而持久化属于
 * service 层，分层规则是 `pages → view → viewmodel → service`，不能反向依赖界面。
 */
class DownloadWire {
  receipt: ReceiptWire = new ReceiptWire();
  recoveryMessage: string = '';
  id: string = '';
  origin: string = 'download';
  originalId: string = '';
  url: string = '';
  name: string = '';
  userNamed: boolean = false;
  path: string = '';
  sourcePage: string = '';
  collectionId: string = '';
  collectionName: string = '';
  collectionFolder: string = '';
  batchId: string = '';
  taskId: string = '';
  status: string = 'queued';
  missingRecovery: boolean = false;
  taskHidden: boolean = false;
  processed: number = 0;
  total: number = 0;
  size: number = 0;
  imageWidth: number = 0;
  imageHeight: number = 0;
  exportedAt: number = 0;
  error: string = '';
  waitReason: string = '';
  forceAnyNetwork: boolean = false;
  createdAt: number = 0;
  finishedAt: number = 0;
  kind: string = 'image';
  animated: boolean = false;
  hdr: boolean = false;
  motionUrl: string = '';
  stillPath: string = '';
  motionPath: string = '';
  auxSize: number = 0;
  note: string = '';
}

class ZipWire {
  receipt: ReceiptWire = new ReceiptWire();
  id: string = '';
  name: string = '';
  path: string = '';
  batchId: string = '';
  collectionId: string = '';
  collectionName: string = '';
  collectionFolder: string = '';
  imported: boolean = false;
  imageCount: number = 0;
  failedCount: number = 0;
  size: number = 0;
  exportedAt: number = 0;
  createdAt: number = 0;
  thumbs: string[] = [];
}

class BatchWire {
  receipt: ReceiptWire = new ReceiptWire();
  id: string = '';
  name: string = '';
  sourcePage: string = '';
  collectionId: string = '';
  collectionName: string = '';
  collectionFolder: string = '';
  status: string = 'downloading';
  error: string = '';
}

class StateWire {
  downloads: DownloadWire[] = [];
  zips: ZipWire[] = [];
  batches: BatchWire[] = [];
  collections: CollectionRecord[] = [];
  concurrency: number = 3;
  wifiOnly: boolean = false;
  themeMode: string = 'system';
  browserUserAgent: string = 'system';
  materialType: string = 'adaptive';
  materialLevel: string = 'adaptive';
  lightEffect: boolean = true;
  hdrEnabled: boolean = true;
  galleryAutoplay: boolean = true;
  gripEnabled: boolean = false;
  appLockEnabled: boolean = false;
  autoLockMinutes: number = 1;
  antiPeepEnabled: boolean = false;
  pictureQuality: string = 'original';
  editQuality: string = 'high';
  downloadLocation: string = 'app';
  customDirUri: string = '';
  customDirName: string = '';
}

export class StoreState {
  /**
   * 把状态编成**不带代理痕迹**的 JSON 文本（写盘用）。
   *
   * 与 `normalized()` 一一对应：那边把裸对象整成模型实例，这边把模型实例摊成线格式。
   * 谁加了字段，两边都要加 —— 有单测盯着（`StoreState` 的「写出去再读回来」那组）。
   */
  static serialize(state: SavedState): string {
    const wire: StateWire = new StateWire();
    wire.downloads = state.downloads.map((item: DownloadItem): DownloadWire => {
      const out: DownloadWire = new DownloadWire();
      out.receipt = ReceiptWire.from(item.receipt);
      out.recoveryMessage = item.recoveryMessage;
      out.id = item.id;
      out.origin = item.origin === 'edited' || item.origin === 'extracted' ? item.origin : 'download';
      out.originalId = item.originalId;
      out.url = item.url;
      out.name = item.name;
      out.userNamed = item.userNamed;
      out.path = item.path;
      out.sourcePage = item.sourcePage;
      out.collectionId = item.collectionId;
      out.collectionName = item.collectionName;
      out.collectionFolder = item.collectionFolder;
      out.batchId = item.batchId;
      out.taskId = item.taskId;
      out.status = item.status;
      out.missingRecovery = item.missingRecovery;
      out.taskHidden = item.taskHidden;
      out.processed = item.processed;
      out.total = item.total;
      out.size = item.size;
      out.imageWidth = item.imageWidth;
      out.imageHeight = item.imageHeight;
      out.exportedAt = item.exportedAt;
      out.error = item.error;
      out.waitReason = item.waitReason;
      out.forceAnyNetwork = item.forceAnyNetwork;
      out.createdAt = item.createdAt;
      out.finishedAt = item.finishedAt;
      out.kind = item.kind;
      out.animated = item.animated;
      out.hdr = item.hdr;
      out.motionUrl = item.motionUrl;
      out.stillPath = item.stillPath;
      out.motionPath = item.motionPath;
      out.auxSize = item.auxSize;
      out.note = item.note;
      return out;
    });
    wire.zips = state.zips.map((zip: ZipItem): ZipWire => {
      const out: ZipWire = new ZipWire();
      out.receipt = ReceiptWire.from(zip.receipt);
      out.id = zip.id;
      out.name = zip.name;
      out.path = zip.path;
      out.batchId = zip.batchId;
      out.collectionId = zip.collectionId;
      out.collectionName = zip.collectionName;
      out.collectionFolder = zip.collectionFolder;
      out.imported = zip.imported;
      out.imageCount = zip.imageCount;
      out.failedCount = zip.failedCount;
      out.size = zip.size;
      out.exportedAt = zip.exportedAt;
      out.createdAt = zip.createdAt;
      out.thumbs = zip.thumbs;
      return out;
    });
    wire.batches = state.batches.map((batch: BatchItem): BatchWire => {
      const out: BatchWire = new BatchWire();
      out.receipt = ReceiptWire.from(batch.receipt);
      out.id = batch.id;
      out.name = batch.name;
      out.sourcePage = batch.sourcePage;
      out.collectionId = batch.collectionId;
      out.collectionName = batch.collectionName;
      out.collectionFolder = batch.collectionFolder;
      out.status = batch.status;
      out.error = batch.error;
      return out;
    });
    wire.collections = state.collections.map((entry: CollectionRecord): CollectionRecord => {
      const out: CollectionRecord = new CollectionRecord();
      out.id = entry.id; out.name = entry.name; out.added = entry.added; out.skipped = entry.skipped;
      return out;
    });
    wire.concurrency = state.concurrency;
    wire.wifiOnly = state.wifiOnly;
    wire.themeMode = state.themeMode;
    wire.browserUserAgent = state.browserUserAgent;
    wire.materialType = state.materialType;
    wire.materialLevel = state.materialLevel;
    wire.lightEffect = state.lightEffect;
    wire.hdrEnabled = state.hdrEnabled;
    wire.galleryAutoplay = state.galleryAutoplay;
    wire.gripEnabled = state.gripEnabled;
    wire.appLockEnabled = state.appLockEnabled;
    wire.autoLockMinutes = state.autoLockMinutes;
    wire.antiPeepEnabled = state.antiPeepEnabled;
    wire.pictureQuality = state.pictureQuality;
    wire.editQuality = state.editQuality;
    wire.downloadLocation = state.downloadLocation;
    wire.customDirUri = state.customDirUri;
    wire.customDirName = state.customDirName;
    return JSON.stringify(wire);
  }

  /** 解析失败（空文件、被截断、根本不是 JSON）返回 `undefined`，由调用方决定兜底策略。 */
  static parse(raw: string): SavedState | undefined {
    try {
      return JSON.parse(raw) as SavedState;
    } catch (error) {
      return undefined;
    }
  }

  /**
   * 把状态整成可以直接用的样子：每条记录都是真的 `@Observed` 模型实例，每个字段都有值。
   *
   * 老版本的状态文件缺字段（`undefined`），手工改过的文件可能写着 `null` —— 两者都在这里
   * 被兜成默认值，所以下游（界面、投递、打包）都不需要再各自防御一次。
   */
  static normalized(state: SavedState): SavedState {
    const safe: SavedState = new SavedState();

    // downloads 里的 finishedAt 有个特殊默认值：老文件没这个字段时退回 createdAt，
    // 否则图库会显示成 1970 年。
    safe.downloads = (state.downloads ?? []).map((entry: DownloadItem): DownloadItem => {
      const item: DownloadItem = new DownloadItem();
      item.receipt = ReceiptWire.restore(entry.receipt, entry.status === 'completed');
      item.recoveryMessage = orString(entry.recoveryMessage, '');
      item.id = orString(entry.id, '');
      item.origin = entry.origin === 'edited' || entry.origin === 'extracted' ? entry.origin : 'download';
      item.originalId = orString(entry.originalId, '');
      item.url = orString(entry.url, '');
      item.name = orString(entry.name, '');
      item.userNamed = orBoolean(entry.userNamed, false);
      item.path = orString(entry.path, '');
      item.sourcePage = orString(entry.sourcePage, '');
      item.collectionId = orString(entry.collectionId, '');
      item.collectionName = orString(entry.collectionName, '');
      item.collectionFolder = orString(entry.collectionFolder, '');
      item.batchId = orString(entry.batchId, '');
      item.taskId = orString(entry.taskId, '');
      item.status = orString(entry.status, 'queued');
      item.missingRecovery = orBoolean(entry.missingRecovery, false);
      item.taskHidden = orBoolean(entry.taskHidden, false);
      item.processed = orNumber(entry.processed, 0);
      item.total = orNumber(entry.total, 0);
      item.size = orNumber(entry.size, 0);
      item.imageWidth = Number.isFinite(entry.imageWidth) && entry.imageWidth > 0 ? entry.imageWidth : 0;
      item.imageHeight = Number.isFinite(entry.imageHeight) && entry.imageHeight > 0 ? entry.imageHeight : 0;
      item.exportedAt = orNumber(entry.exportedAt, 0);
      item.error = orString(entry.error, '');
      item.waitReason = orString(entry.waitReason, '');
      item.forceAnyNetwork = orBoolean(entry.forceAnyNetwork, false);
      item.createdAt = orNumber(entry.createdAt, 0);
      item.finishedAt = orNumber(entry.finishedAt, item.createdAt);
      item.kind = orString(entry.kind, 'image');
      item.animated = orBoolean(entry.animated, false);
      item.hdr = orBoolean(entry.hdr, false);
      item.motionUrl = orString(entry.motionUrl, '');
      item.stillPath = orString(entry.stillPath, '');
      item.motionPath = orString(entry.motionPath, '');
      item.auxSize = orNumber(entry.auxSize, 0);
      item.note = orString(entry.note, '');
      return item;
    });

    safe.zips = (state.zips ?? []).map((entry: ZipItem): ZipItem => {
      const zip: ZipItem = new ZipItem();
      zip.receipt = ReceiptWire.restore(entry.receipt, true);
      zip.id = orString(entry.id, '');
      zip.name = orString(entry.name, '');
      zip.path = orString(entry.path, '');
      zip.batchId = orString(entry.batchId, '');
      zip.collectionId = orString(entry.collectionId, '');
      zip.collectionName = orString(entry.collectionName, '');
      zip.collectionFolder = orString(entry.collectionFolder, '');
      zip.imported = orBoolean(entry.imported, false);
      zip.imageCount = orNumber(entry.imageCount, 0);
      zip.failedCount = orNumber(entry.failedCount, 0);
      zip.size = orNumber(entry.size, 0);
      zip.exportedAt = orNumber(entry.exportedAt, 0);
      zip.createdAt = orNumber(entry.createdAt, 0);
      // `??` 同时兜 undefined 与 null（`=== undefined` 放不过 null，见 model/Models.ets 的说明）。
      zip.thumbs = entry.thumbs ?? [];
      return zip;
    });

    safe.batches = (state.batches ?? []).map((entry: BatchItem): BatchItem => {
      const batch: BatchItem = new BatchItem();
      batch.receipt = ReceiptWire.restore(entry.receipt);
      batch.id = orString(entry.id, '');
      batch.name = orString(entry.name, '');
      batch.sourcePage = orString(entry.sourcePage, '');
      batch.collectionId = orString(entry.collectionId, '');
      batch.collectionName = orString(entry.collectionName, '');
      batch.collectionFolder = orString(entry.collectionFolder, '');
      batch.status = orString(entry.status, 'downloading');
      batch.error = orString(entry.error, '');
      return batch;
    });
    safe.collections = (state.collections ?? []).filter((entry: CollectionRecord): boolean =>
      entry !== null && typeof entry.id === 'string' && entry.id.length > 0)
      .map((entry: CollectionRecord): CollectionRecord => {
        const out: CollectionRecord = new CollectionRecord();
        out.id = entry.id; out.name = orString(entry.name, '网页素材');
        out.added = orNumber(entry.added, 0); out.skipped = orNumber(entry.skipped, 0);
        return out;
      });

    safe.concurrency = Math.max(1, Math.min(10, orNumber(state.concurrency, 3)));
    safe.wifiOnly = orBoolean(state.wifiOnly, false);
    safe.themeMode = orString(state.themeMode, 'system');
    safe.browserUserAgent = BROWSER_USER_AGENTS.option(orString(state.browserUserAgent, 'system')).id;
    safe.materialType = orString(state.materialType, 'adaptive');
    safe.materialLevel = MATERIAL_LEVELS.normalize(orString(state.materialLevel, 'adaptive'));
    safe.lightEffect = orBoolean(state.lightEffect, true);
    safe.hdrEnabled = orBoolean(state.hdrEnabled, true);
    safe.galleryAutoplay = orBoolean(state.galleryAutoplay, true);
    safe.gripEnabled = orBoolean(state.gripEnabled, false);
    safe.appLockEnabled = orBoolean(state.appLockEnabled, false);
    const lockMinutes: number = orNumber(state.autoLockMinutes, 1);
    safe.autoLockMinutes = lockMinutes === 0 || lockMinutes === 1 || lockMinutes === 5 || lockMinutes === 15
      ? lockMinutes : 1;
    safe.antiPeepEnabled = orBoolean(state.antiPeepEnabled, false);
    safe.customDirUri = orString(state.customDirUri, '');
    safe.customDirName = orString(state.customDirName, '');
    safe.pictureQuality = normalizeQuality(orString(state.pictureQuality, ''));
    safe.editQuality = normalizeEditQuality(orString(state.editQuality, ''));
    // 下载位置的归一依赖 customDirUri，所以放在它之后。
    safe.downloadLocation =
      normalizeLocation(orString(state.downloadLocation, 'app'), safe.customDirUri);
    return safe;
  }
}
