import { SaveReceipt } from './SaveReceipt';

/** One image found by scanning a page, before it becomes a download. */
@ObservedV2
export class PictureItem {
  /**
   * 这个**实例**的身份，只给 ForEach 当 key 用。
   *
   * 不能拿「url + 选中状态」拼 key：那样每点一次选中/反选，key 就全变，ArkUI 会把整个网格
   * 拆掉重建 —— `Thumb` 里的 `Image` 跟着重建、远程缩略图重新下载解码，界面就闪（真机实测：
   * 19 张图点一次「全选」新建 19 个 SelectTile）。而只拿 url 当 key 又会踩另一个坑：
   * 换页后如果新旧页面有同一个图片地址，`scan()` 会建新实例，但 ForEach 见 key 没变就复用旧
   * 组件，`@ObjectLink` 仍绑着上一页的旧对象（选中态、描述全是旧的）。
   *
   * 所以身份必须来自**实例**：选中状态变它不变（原地刷新），换实例它才变（该重建就重建）。
   * `scan()` 内部按 url 复用旧对象（`found.set(old.url, old)`），所以同一张图在多次扫描之间
   * 身份是稳定的，扫到更多图时也不会整屏重建。
   *
   * 由 Index 在每次 `new` 之后用 `nextPictureUid()` 赋值 —— 不放构造函数里：构造期写字段会绕开
   * 观察代理（V1 的 `@Observed` 与 V2 的 `@ObservedV2` 都一样，只是 V2 的代理按 `@Trace` 逐个字段
   * 记录，所以下面每个字段都要单独标）。
   */
  @Trace uid: string = '';
  @Trace id: string = '';
  @Trace url: string = '';
  /** Current page image address, used to match a long press to an upgraded scan result. */
  @Trace sourceUrl: string = '';
  /** The element's src may differ from currentSrc when srcset is active. */
  @Trace elementUrl: string = '';
  @Trace name: string = '';
  @Trace description: string = '';
  @Trace selected: boolean = false;
  @Trace userNamed: boolean = false;
  /** 当前下载地址对应的原文件尺寸；可来自浏览器或缩略图解码，0 表示未知。 */
  @Trace width: number = 0;
  @Trace height: number = 0;
  /** 网页元数据指向的候选主图；仅用于提示，不自动选中。 */
  @Trace featured: boolean = false;
  /**
   * 'image' | 'livephoto'，见 `MediaFormat.mediaKindOf`。
   *
   * 实况照片包（`.livp` / `.livephoto`）也从「发现」页选中下载，但它要按**整包单文件**处理：
   * 不进 ZIP 批次、不按图片扩展名改名、下完还要解包。类型在发现阶段就带下来，
   * 后面（下载 / 投递 / 预览）不再靠重新嗅探文件名来判断。
   */
  @Trace kind: string = 'image';
  /**
   * 实况照片的动态部分地址（目前只有微博这类「静图 + 视频分开给」的站点会有值）。
   * 有值时 `kind` 是 `livephoto`，下载层会把静态图与这段视频打包成 `.livp`。
   */
  @Trace motionUrl: string = '';
}

/** One image download, from the queue through to the finished file. */
@ObservedV2
export class DownloadItem {
  @Trace receipt: SaveReceipt = new SaveReceipt();
  @Trace recoveryMessage: string = '';
  @Trace id: string = '';
  /** 'download' | 'edited' | 'extracted'; local copies have an empty download URL. */
  @Trace origin: string = 'download';
  @Trace originalId: string = '';
  @Trace url: string = '';
  @Trace name: string = '';
  @Trace userNamed: boolean = false;
  @Trace path: string = '';
  @Trace sourcePage: string = '';
  @Trace collectionId: string = '';
  @Trace collectionName: string = '';
  @Trace collectionFolder: string = '';
  @Trace batchId: string = '';
  @Trace taskId: string = '';
  @Trace status: string = 'queued';
  /** Missing local original is being restored into this same library record. */
  @Trace missingRecovery: boolean = false;
  /** Hide a settled download from Tasks while retaining its library asset and duplicate history. */
  @Trace taskHidden: boolean = false;
  @Trace processed: number = 0;
  @Trace total: number = 0;
  /** 当前进程内的实测速度；重启后等待新采样，不从旧进度推测。 */
  @Trace speedBps: number = 0;
  @Trace etaSeconds: number = 0;
  /** Final on-disk byte count, recorded when the download completes. */
  @Trace size: number = 0;
  /** Display-oriented dimensions of the gallery cover; zero means not indexed yet. */
  @Trace imageWidth: number = 0;
  @Trace imageHeight: number = 0;
  /** Last confirmed export to a user-selected system location. */
  @Trace exportedAt: number = 0;
  @Trace error: string = '';
  /** 等待原因：'' | 'wifi' | 'resource' | 'retry'；仅 status 为 waiting 时有意义。 */
  @Trace waitReason: string = '';
  /** 本次任务是否在仅 Wi-Fi 策略下获批使用移动网络（用户点「用移动网络重试」后为 true）。 */
  @Trace forceAnyNetwork: boolean = false;
  /** 已经失败的次数；网络中断类失败自动重试一次，用它与卡片文案。 */
  @Trace attempts: number = 0;
  @Trace createdAt: number = 0;
  /** When the download finished, used for the gallery's timestamp. */
  @Trace finishedAt: number = 0;
  /**
   * 'image' | 'livephoto'。
   *
   * `path` / `name` / `size` 对两种类型语义一致：都是**用户拿到手的那个文件**
   * （实况照片就是原始 `.livp` 包，导出、分享、改名、占用统计都以它为准）；
   * 解包出来的静图与视频另外记在 stillPath / motionPath 上。
   */
  @Trace kind: string = 'image';
  /** 动图（GIF / WebP 且文件头带多帧标记）；图库网格据此改画静止首帧。 */
  @Trace animated: boolean = false;
  /** 源文件是 HDR（HEIF / 带 gain map 的 JPEG）；图库角标用。旧记录统一按 SDR 处理。 */
  @Trace hdr: boolean = false;
  /** 合成实况照片时动态部分的源地址；普通 `.livp` 直链下载时为空。 */
  @Trace motionUrl: string = '';
  /** 实况照片解出来的静图（封面、相册里的图片资源）。 */
  @Trace stillPath: string = '';
  /** 实况照片解出来的视频（MovingPhotoView 的动态部分、相册里的视频资源）。 */
  @Trace motionPath: string = '';
  /** 解包出来的字节数：size 只算原始包，占用统计要两个一起加，见 DownloadStore.usedBytes。 */
  @Trace auxSize: number = 0;
  /** 非致命说明（例如「实况照片包解压失败，已保留原文件」），预览页拿来当提示文案。 */
  @Trace note: string = '';
}

/** A ZIP archive produced by packing a batch. */
@ObservedV2
export class ZipItem {
  @Trace receipt: SaveReceipt = new SaveReceipt();
  @Trace id: string = '';
  @Trace name: string = '';
  @Trace path: string = '';
  @Trace batchId: string = '';
  @Trace collectionId: string = '';
  @Trace collectionName: string = '';
  @Trace collectionFolder: string = '';
  @Trace imported: boolean = false;
  @Trace imageCount: number = 0;
  @Trace failedCount: number = 0;
  @Trace size: number = 0;
  /** Last confirmed export to a user-selected system location. */
  @Trace exportedAt: number = 0;
  @Trace createdAt: number = 0;
  /** Source URLs of a few members, kept only to draw the stacked preview. */
  @Trace thumbs: string[] = [];
}

/** A ZIP-in-progress: the batch groups its member downloads. */
@ObservedV2
export class BatchItem {
  /** Enqueue-time save plan; transferred to the final ZIP without reading new defaults. */
  @Trace receipt: SaveReceipt = new SaveReceipt();
  @Trace id: string = '';
  @Trace name: string = '';
  @Trace sourcePage: string = '';
  @Trace collectionId: string = '';
  @Trace collectionName: string = '';
  @Trace collectionFolder: string = '';
  @Trace status: string = 'downloading';
  @Trace error: string = '';
}

/** Enqueue totals remain available after a ZIP replaces its member tasks. */
export class CollectionRecord {
  id: string = '';
  name: string = '';
  added: number = 0;
  skipped: number = 0;
}

/** Everything that survives a restart. */
export class SavedState {
  downloads: DownloadItem[] = [];
  zips: ZipItem[] = [];
  batches: BatchItem[] = [];
  collections: CollectionRecord[] = [];
  concurrency: number = 3;
  wifiOnly: boolean = false;
  /** 'system' | 'light' | 'dark' */
  themeMode: string = 'system';
  /** Browser User-Agent profile: system ArkWeb, Android Chrome, or desktop Chrome. */
  browserUserAgent: string = 'system';
  /** 'adaptive' | 'immersive' */
  materialType: string = 'adaptive';
  /**
   * 沉浸光感材质等级，取值对应 hdsMaterial.MaterialLevel：
   * 'exquisite' 精美(0) | 'gentle' 轻柔(1) | 'smooth' 流畅(2) | 'adaptive' 自适应(10)。
   */
  materialLevel: string = 'adaptive';
  /** Whether the immersive material lights up under touch. */
  lightEffect: boolean = true;
  /** 预览时是否按 HDR 解码/显示；关闭后统一走 SDR。 */
  hdrEnabled: boolean = true;
  /** 图库可见动图是否自动播放；关闭后只显示首帧。 */
  galleryAutoplay: boolean = true;
  /** 智感握姿：主操作是否跟随握持手。 */
  gripEnabled: boolean = false;
  /** 应用锁与后台自动锁定间隔（分钟；0 表示立即认证）。 */
  appLockEnabled: boolean = false;
  autoLockMinutes: number = 1;
  /** 防窥保护：检测到他人窥视时是否遮罩内容。 */
  antiPeepEnabled: boolean = false;
  /** 扫描取图策略：'original' 原图优先（默认）| 'display' 网页显示图 | 'all' 每个候选地址各收一张。 */
  pictureQuality: string = 'original';
  /** 编辑副本科质：'high' 高质量 JPEG（默认）| 'compact' 体积优先 JPEG | 'lossless' 无损 PNG。 */
  editQuality: string = 'high';
  /** 下载位置：'app' 应用文件 | 'gallery' 系统相册 | 'custom' 自定义目录。 */
  downloadLocation: string = 'app';
  /** 自定义目录的 URI 与显示名；只有 downloadLocation 为 'custom' 时有效。 */
  customDirUri: string = '';
  customDirName: string = '';
}

/**
 * 老状态文件里可能缺字段（`undefined`），也可能显式写着 `null`（JSON 里两者都能出现）。
 *
 * 只判 `undefined` 是不够的：`null` 会原样穿过 `=== undefined` 判断，被赋给 `number` / `boolean`
 * 字段后，界面拿到的是 NaN 或空白。所以三个兜底函数都把 `null` 一起当缺失处理。
 */
export function orNumber(value: number | null | undefined, fallback: number): number {
  return value === undefined || value === null ? fallback : value;
}

export function orBoolean(value: boolean | null | undefined, fallback: boolean): boolean {
  return value === undefined || value === null ? fallback : value;
}

export function orString(value: string | null | undefined, fallback: string): string {
  return value === undefined || value === null ? fallback : value;
}

/**
 * 下载失败的可操作分类。
 *
 * 返回值只给界面选出口：'auth' 过期登录 / 防盗链，'missing' 链接失效，
 * 'network' 可自动重试的断网或超时，'storage' 写盘与权限问题，'server' 服务端错误，其余 'other'。
 */
export function failureKindOf(error: string): string {
  const value: string = (error || '').toLowerCase();
  if (/\b(401|403)\b|登录|cookie|unauthorized|forbidden|防盗链|鉴权/.test(value)) { return 'auth'; }
  if (/\b(404|410)\b|链接失效|not found/.test(value)) { return 'missing'; }
  if (/保存下载文件失败|permission|permission denied|eacces|enospace|磁盘|空间不足|权限/.test(value)) {
    return 'storage';
  }
  if (/\b5\d\d\b|HTTP 5|服务器/.test(value)) { return 'server'; }
  if (value.length === 0 || /网络|超时|连接|断网|dns|timeout|network|socket|reset|econn/.test(value)) {
    return 'network';
  }
  return 'other';
}
