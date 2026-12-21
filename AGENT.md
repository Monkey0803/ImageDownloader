# 图片下载管理 — 工程结构

鸿蒙 stage 模型应用，界面按原型 `designs/image-downloader-ui/` 实现。**改动界面时先读下面三个文件**。

## Must-read files

| File | Why |
|------|-----|
| `entry/src/main/ets/pages/Index.ets` | `@Entry` **组合根**：持有 `ShellViewModel`，只转发页面生命周期与根容器；壳层实现见 `viewmodel/ShellViewModel.ets` 与 `view/shell/ShellRoot.ets` |
| `entry/src/main/ets/viewmodel/ShellViewModel.ets` | 壳层状态、五个 ViewModel 装配、Store/分享/Widget 订阅、导航栈、提示、返回链与几何委托 |
| `entry/src/main/ets/view/shell/ShellRoot.ets` | `HdsNavigation` / `HdsTabs` 组合、根标题配置、`pageMap` 分发、任务标题浮层与应用锁遮罩 |
| `entry/src/main/ets/viewmodel/*.ets` | 主页面、Viewer、预览工具、双图对比、动图帧保存及 ImageEditor 的 `@ObservedV2` ViewModel |
| `entry/src/main/ets/view/screens/*.ets` | 四个 `@ComponentV2` 页面：Discover / Tasks / Library / Settings（展示与事件转发） |
| `entry/src/main/ets/pages/Viewer.ets` | 大图预览组件，由 Index 的 HDS 目的地承载；同文件的 `@Entry` 兼容测试控制器直开 |
| `entry/src/main/ets/pages/ImageEditor.ets` | 编辑副本组件，由 Index 的 HDS 目的地承载；同文件的 `@Entry` 兼容测试控制器直开 |
| `entry/src/main/ets/theme/Tokens.ets` | 设计令牌；颜色在 `resources/{base,dark}/element/color.json` |
| `entry/src/main/ets/theme/Metrics.ets` | 页面几何：安全区 + 标题栏 / 页签栏 / 滚动阈值（`ScreenMetrics`） |
| `entry/src/main/resources/base/profile/main_pages.json` | 页面路由，新增页面时必须同步更新 |

## UI 规范与窗口适配

UI 的尺寸、字号、色值、交互状态与验收规则统一以根目录 `AGENTS.md` 为准。资源 `float.json` / 浅深色 `color.json` 是令牌来源，运行 `node scripts/sync-ui-tokens.cjs` 更新生成物，不手改 `UiValues.ets`。

- 主包与测试模块均支持 phone / tablet。使用当前窗口的 `UIContext.px2vp/vp2px` 测量尺寸，不能由截图像素或 DisplayManager 密度推定应用窗口宽度。
- 全屏背景使用各主页面根容器的100%尺寸、背景与显式 `expandSafeArea(SYSTEM, TOP/BOTTOM)`，不在 EntryAbility 强制全局 `setWindowLayoutFullScreen`。`loadContent` 成功、UIContext 可用后挂载安全区/折叠监听，窗口阶段代次防止销毁后的晚回调重挂；主题系统栏前景色和预览显隐仍由 SystemBars 管理。组件模式回归见 `docs/qa/2026-12-04-expand-safe-area/`。
- 发现页保留 `Index` 地址栏浮层；根外壳使用同一路由栈的 `HdsNavigation`，底部仍为 HdsTabs，批量子页面保留 HdsNavDestination。HDS MINI 主标题槽固定 56vp（系统 API 尺寸例外），`stackBuilder` 只承载该高度内的现有标题与操作；内置主标题在本机 1/1.3/2 字号下字形未放大，因此不能直接代替项目 fp 标题。默认字号主副标题能放入 56vp；放大后副标题经 `bottomBuilder` 单独增高，图库分段与 Search 始终在 bottomBuilder。`Metrics` 统一计算主标题、附加区域、原生 Search 外沿与滚动占位，普通窗口的组件安全布局已避让标题顶部，根标题与批量子页 `avoidLayoutSafeArea=false`，正文占位只累计一次。标题背板由 HDS 与当前页签的 `bindToScrollable` 管理，材质开启时使用从实际滚动原点起20vp的 GRADIENT_BLUR：List / WaterFlow 传入同一 contentStartOffset 的负值作为阈值起点，Scroll起点为0，maskExtraHeight=0，由HDS覆盖包含bottomBuilder的完整TitleBar，不额外向正文延伸蒙层；关闭或不可用时同步设置 BlurStrategy.DISABLE、关闭热控并使用语义实色，bottomBuilder 复用原容器显式补满同一高度的背景（开启时透明），Tabs 同步禁用模糊，并由原标签背景拼成实色胶囊（SDK 26.0.0 的 floating 背景不响应链式 barBackgroundColor；标签显式clip(false)避免圆角裁掉大字号文字），不能仅设置 MaterialType.NONE。不再在 builder 中手绘材质或维护额外滚动进度。
- 结果、批量、发现预览、批量图片预览、图库/任务大图及编辑器使用同一个 HDS 路由栈；主栏目仍由 HdsTabs 管理。全屏预览与编辑隐藏 HDS 标题栏并保留沉浸布局。测试控制器直开 Viewer / ImageEditor 的 `@Entry` 是兼容入口，不参与正常应用导航。
- 预览、对比的沉浸式头部通过 `Metrics.overlayTopInset()` 避让状态栏和窗口 caption；编辑器测量内部Column的实际高度与窗口坐标，只补尚未由布局避让的顶部/底部安全区，画布及工具上限按实际可用区计算，折痕转换到Column坐标；`getWindowDecorHeight()` 返回 vp，不能再次 px2vp。窗口状态、尺寸、安全区变化由 `SafeAreaController` 订阅并在销毁时释放。
- 全屏预览方向由 `service/PreviewOrientation` 统一管理：图库/任务大图与发现页/批量预览在预览期间使用 `window.Orientation.AUTO_ROTATION`，不受控制中心旋转锁影响，手机横握即横屏；退出恢复进入前偏好，编辑页与主页面不跟随。折展重选只切 `UNSPECIFIED` → `AUTO_ROTATION`，不显式锁死横竖屏。
- 字号随系统，最高 2 倍；宽度 320/360/600/840vp 与字号 1/1.3/2 的最新紧凑 GUI 回归记录在 `docs/qa/2026-12-03-ui-compact/`，历史完整媒体回归见 `docs/qa/2026-12-03-ui-followup/`。测试控制器与可清理媒体夹具仅在 `ohosTest` 中，不进入主包。
- 紧凑几何统一由 `UiValues` → `ResponsiveLayout` → `ScreenMetrics` 提供：页边距 12/16/24、网格间距 6；普通/小按钮 40/32，图标默认 40 且尊重调用尺寸，选择按钮 36、预览胶囊 40/44、预览纵排工具 52、编辑工具 44、紧凑分段 28/32。不得再用统一 48vp 最小外层撑大按钮。大字号按文字行高增高，普通输入框仍最小 48；搜索/地址栏默认 40、设置下拉控件默认 32，分别使用独立几何，字号放大时按正文行高增高。
- 标题、Search 与列表占位共享几何；图库控件行取输入框与分段实际高度的最大值，并保留原生 Search 材质外沿避让。底栏居中宽度默认 240vp，2 倍字号按四个标签的文字与内边距放宽至 256vp，通过 HDS floating 的 small/medium/large barWidth 显式同步；默认高度 56、大字号可增至 64；`SafeAreaController.updateFontScale()` 同步刷新缓存，不能等窗口 resize 才更新滚动底部占位。
- `SystemBars` 统一串行设置系统栏前景：`ThemeController` 和 Ability 的主题/前台回调刷新语义主文字色；沉浸预览期间保留白色，最后一个沉浸持有者退出后恢复最新主题色，避免手动深色仍显示黑色状态栏。
- `UiPort.confirm()` 的可选 `destructive` 只控制危险确认文字颜色；删除、清空调用显式传入，取消及业务回调语义不变。
- `ResponsiveLayout.stackedDetails` 统一判断窄屏大字排布：窗口宽度除以字号比例小于 300 时，设置复用 `StackedRow`、任务详情与操作分行、编辑标题与按钮分行；不得靠降低字号维持横排。操作超宽时换行或横向滚动，保留完整操作名。
- `AppSegmentButton` 保留每项 `TextModifier.minFontScale(1).maxFontScale(2)`。仅传 `LengthMetrics.fp` 不足以覆盖原生分段自身的缩放上限；须量化实际文字随字号变化，不能用控件占位变大代替文字放大，设备证据见上述回归报告。
- 所有业务半模态面板统一使用 `AppSheet` 的沉浸材质表面，包括确认下载、浏览面板及动态媒体详情；不在调用方按内容或媒体类型关闭材质。用户关闭沉浸光感、选择无材质或设备不支持时，由 `AppSheet` 统一回退语义实色。动态媒体场景需在真机检查播放流畅度和文字可读性。

## 分层

```
model/     @ObservedV2 数据模型（字段逐个 @Trace）+ 设置选项表（含取值归一）+ 导航常量
util/      纯计算（网格切行 / 补空格）+ 提示闩（ToastLatch）
theme/     设计令牌 + 页面几何
service/   系统能力与业务：DownloadStore / StoreState / Naming / Delivery / FileActions /
           GripSensor / AntiPeep / Clipboard / ThemeController / MaterialSupport /
           PageScanner / PictureFactory / UiPort / MediaFormat（纯格式判定）/
           StillFrames（动图首帧）/ LivePhoto（.livp 解包与动态照片加载）/
           LibraryCatalog（收藏、标签及索引）/ LibraryAnalysis（按需 OCR、相似图）/
           LibraryImageReader（统一 EXIF 解码）/ EditExport、EditJournal、ImageEditorWorkflow（独立副本与恢复）
viewmodel/ @ObservedV2 ViewModel：状态 + 行为 + @Computed 派生；业务动作由界面事件调用（ShellViewModel 负责壳层编排）
view/      Icons / Widgets / Cards + screens/（四个页面）+ shell/（ShellRoot / ShellTabs / ShellOverlays、标题与路由目的地）
pages/     Index（组合根）、Viewer（大图预览）、ImageEditor（编辑副本）
```

业务依赖方向是**单向**的：`pages / view → viewmodel → service → model`，`theme` / `util` 谁都能用。
装配入口 `Index` 可以直接初始化和订阅 service；媒体绘制组件可以持有与组件生命周期绑定的
PixelMap、动画播放和屏幕效果服务。详细职责见 `docs/architecture/mvvm.md`。
反向的那一步（VM 要弹提示 / 推页面 / 拿 Context）走 `service/UiPort.ets` 这一个端口，由 `Index`
在 `aboutToAppear` 里注入 —— 所以 ViewModel 里没有任何 `getUIContext()`。

- `view/` — 纯展示组件。`Icons.ets` 的 `ICON_PATHS` 由 `designs/image-downloader-ui/tools/gen-icons.cjs` 生成，
  不要手改路径数据；`SYMBOL_RES`（图标名 → `sys.symbol.*`）是手写的，生成器会原样保留。
  **加图标时先在这里找系统符号**，找不到才回落路径；只挑官方 Symbol 词典（`designs/harmonyos-mobile/assets/hmsymbol-map.json`）
  里的名字，因为 HTML 原型 `designs/image-downloader-ui/icons.jsx` 的 `HMSYMBOL` 是这份表的镜像，两边要同步改。
  设置页每行的图标底色/字色由 `ListRow` / `StackedRow` **固定**为品牌色（原来有个 `brandTone` 开关，
  会造成同一个卡片里两种观感，已删）。
- `service/DownloadStore.ets` — 下载队列、打包、记录的增删改、以及投递结果的落地（常驻说明 + Toast）；
  界面只通过它改数据。高频进度走 `notifyProgress()`（每秒合并快照并异步写盘），
  状态跃迁与用户操作走 `notify()`（同步确认落盘）。通知类型分为 content / progress / notice / settings，
  字节进度只更新任务摘要，不得重建图库或预览；尺寸补全、路径与状态变化必须发送 content。
  纯计算与其它两层**不在这里**：命名 → `service/Naming.ets`，落盘状态编解码 → `service/StoreState.ets`，
  第二落点（相册 / 自定义目录）→ `service/Delivery.ets`。
- `service/Delivery.ets` — 投递层：投递目标分派、相册投递的 800ms 防抖、退出时取消待弹的系统框。
  它的失败语义是独立的（**投递失败绝不能把下载判成失败**），所以只负责送文件 + 如实报结果；
  「怎么告诉用户」通过注入的 `report` 回到商店的 `noteDelivery`。注入项都是**函数**
  （`target()` / `context()` / `alive()`）。新任务入队时读取默认位置并固定到 SaveReceipt，
  批次及其成员保留同一计划，完成后传递给 ZIP；首次投递和重试均不读取后续默认位置。
  `queued` 回执表示尚未开始另存，不能按 `pending` 系统确认中断处理；completed 原件若仍为
  queued，恢复为可重试的 interrupted（应用内目标直接为 local）。旧任务无计划时首次投递捕获一次默认值。
- `service/StatePersistence.ets` — 原子状态文件写入。关键事务同步返回成功/失败；进度异步 IO 串行合并，版本检查与同步改名之间不得插入 await。
- `service/DownloadRetryPolicy.ets` — 手动重试重置与自动重试资格的纯规则；文件清理和系统任务仍由商店编排。
- `service/Naming.ets` — 文件名 / 扩展名的纯计算（零 IO、零状态）。`uniqueName` **不在**这里：
  它要查磁盘和下载记录，属于商店。
- `service/StoreState.ets` — 落盘状态的 `parse`（坏 JSON → `undefined`）与 `normalized`
  （补默认值 + 把裸对象变成 `@ObservedV2` 实例 + 取值归一）。`DownloadStore.adopt` 只负责赋值。
  写盘则走 `StoreState.serialize()` 的显式线格式 —— **不能直接 stringify 模型实例**，见坑 19。
- `service/DownloadAvailability.ets` — 图库与预览共用的文件可用性快照；由 ViewModel 同步并提供给界面，避免卡片渲染时同步检查文件。
- `util/ScrollAnchor.ets` — 发现与图库共用的滚动恢复控制器，按稳定 key 合并重排并取消过期回调；调度可注入测试。
- `service/FileActions.ets` — 单个已落盘文件的系统操作：导出 / 存相册 / 分享 / 拷进用户目录，
  以及目录选择与授权。**ViewerViewModel 与各 ViewModel 都从这里调**，不要各自再写一份。
  「存相册」对动图有兜底（首帧转 JPEG 再存）与实况照片的成对投递，都在这一个文件里。
- `service/MediaFormat.ets` — 媒体格式判定（**纯函数、零 IO**）：扩展名与类型（image / livephoto / video）、
  动图的头部特征（GIF 的 `NETSCAPE2.0` / 多图形控制扩展，WebP 的 `VP8X` ANIM 位）、ZIP 魔数。
  `Naming` 的扩展名白名单、地址栏的直链识别、投递层的视频类型判断都读它这一份。
- `service/BatchLinks.ets` — 批量直链的**纯逻辑**：逐行状态（有效 / 待确认 / 重复 / 无效）、原因、
  重复行指向、HEAD 响应分类和探测结果合并。零 IO，宿主测试可直接加载。
- `service/BatchLinkProbe.ets` — 批量直链的按需 HEAD 探测：并发 4、单请求 2.5s、整轮 8s、最多 60 条，
  **不带 Cookie**；只缓存确定的 image/page 结论，超时/405/403 等一律返回未知由界面保留“仍可导入”。
- `service/StillFrames.ets` — 动图的「静止首帧」：读文件头判动图（带缓存）、解码第 0 帧成 `PixelMap`
  （长边封顶、LRU 缓存 64 条 / 16 MiB；在用句柄卸载后才释放）。最多2路并发，最后一个持有者卸载后取消待办，避免快速滚动留下解码积压。只给 `view/Thumb.ets` 的 `Thumb` 用，见下面坑 17。
- `service/ThumbnailMotionBudget.ets` — 缩略图共享播放配额：稳定350ms后最多2个播放位，每4秒公平轮换；Thumb随离屏、来源变化和后台释放租约。图库滚动期间只画首帧，ScrollState.Idle及停止事件均须恢复播放资格。全屏预览不使用这个配额。
- `service/ThumbnailImages.ets` — `Thumb` 的静态缩略图渲染管线：读取真实尺寸、中心裁剪后缩放、PNG临时缓存。
  与 `StillFrames` 一样仅由图片展示组件使用；网格请求不携带网页身份信息，最多2并发，并按组件生命周期取消。
- `service/LivePhoto.ets` — Apple 实况照片包（`.livp` / `.livephoto`）的解包与播放：解成静图 + 视频
  （两个平台硬约束见坑 15）、用 `loadMovingPhoto` 装成 `MovingPhoto`。**不改下载状态**：
  解包失败只回一句 `message`，由商店记进 `DownloadItem.note`。
- `util/Toast.ets` — 「弹一句、2.6 秒后自己消失」的提示闩，Index 与 Viewer 共用；
  `release()` 之后 `show()` 空操作，所以页面销毁后晚到的异步回调不会再写 `@Local`。
- `util/NoticeDialog.ets` — 常驻提示的系统 CustomDialog 宿主（`openCustomDialog`，顶部非模态，Index 与 Viewer 共用）。
  表面（底色 / 圆角 / 阴影 / **沉浸光感材质**）由弹窗容器渲染，卡片只排内容；`suspend()` 供防窥 / 应用锁 /
  进预览页时收起 —— 系统弹窗层比页内遮罩更高，不收起会越过遮罩泄漏文案。
- `service/GripSensor.ets` — 智感握姿：订阅 motion 的 `holdingHandChanged`，暴露 `hand` / `supported` / `problem`；
  开关（`DownloadStore.gripEnabled`）就是订阅的开关，界面只读状态，不直接碰 motion。
- `service/AntiPeep.ets` — 防窥保护：订阅 Device Security Kit 的 `dlpAntiPeep`，暴露 `peeking` / `supported` /
  `subscribed` / `systemSwitchOn` / `problem`；三层 gating（应用开关 → 系统开关 → 订阅）和
  `canIUse('SystemCapability.Security.DlpAntiPeep')` 守卫都在这个文件里，界面只读状态。
- `service/PageScanner.ets` — 网页图片扫描：**策略**给三档取址顺序、**模板方法**跑「重扫到张数稳定」，
  并带代次保护（换页后上一页的结果一律丢弃）。界面只收到 `onProgress` 与三个终态事件。
- `service/PictureFactory.ets` — `PictureItem` 的构造与按 url 合并（**工厂方法**）。`uid` 必须在这里
  `new` 之后赋值 —— 见 `model/Models.ets` 里 `PictureItem.uid` 的说明。
- `service/UiPort.ets` — ViewModel 反向依赖界面的唯一出口；默认全是安全空操作。
- `service/Clipboard.ets` — 只在系统 `PasteButton` 点击授权成功后读取；按 `hasData → getData` 顺序检查，并把失败阶段和错误码写入日志。
- `service/SiteSession.ets` — 网站登录会话：所有业务 Cookie 读取走 `cookieFor()`；按 origin 记录最近需要登录的站点、保持登录偏好与清理。
  底层纯 Web 读取在 `service/CookieHeader.ets`（只依赖 ArkWeb），页面扫描链路也复用它。
  按站点退出登录是 best-effort（系统没有按 URL 删除 Cookie 的 API），用 `configCookieSync` 逐个置过期并清 `WebStorage`；
  「清除全部网站登录」才是确定性出口。站点记录只保存 origin / host，不保存 Cookie 或页面标题。
- `service/ThemeController.ets` / `service/MaterialSupport.ets` — 主题映射与设备材质能力探测（只此一份）。
- `model/SettingsOptions.ets` — `ChoiceSet`（表 + 默认项 + 查询 + `normalize` 归一）与五张选项表；
  `normalizeLocation` / `normalizeQuality` 也在这里 —— 它们是**设置取值的合法性判据**，
  存盘的解码（StoreState）与实时 setter（DownloadStore）都调它，所以只能有一份。
  说明文案策略（`QualityHints` / `LocationHints`）同样在这。
- `model/Models.ets` — `@ObservedV2` 模型 + `@Trace` 字段，卡片以 `@Param` 收下、直接读字段即自动订阅。
- `model/SiteLogin.ets` — `SiteLoginRecord`（`@ObservedV2` + `@Trace`）与写盘 DTO；站点登录列表不能直接 `JSON.stringify` 观察代理。
- `EntryAbility.ets` — 开全屏布局并读取系统栏、手势区与挖孔避让区，写入 `SCREEN_INSETS`；
  销毁时调 `DownloadStore.shutdown()`（清掉待存相册的定时器与合并写盘）。

## 状态管理 V2（整个应用已经迁完）

应用组件使用 `@ComponentV2`，可观察模型与 ViewModel 使用 `@ObservedV2` + `@Trace`；
仓库里**没有** `@Component` / `@State` / `@Prop` / `@Link` / `@ObjectLink` / `@Observed` / `@StorageProp` 的声明了
（`grep` 一遍即可确认）。家族映射与实测踩出来的规则：

| V1 | V2 | 备注 |
|---|---|---|
| `@Component` | `@ComponentV2` | 一个 struct 只能属于一个家族 |
| `@State` | `@Local` | |
| `@Prop` | `@Param` | 父组件传值；子组件**不能**写 |
| `@Link` | `@Param` + `@Event` | 由持有状态的一方改自己再传下来（坑 21） |
| `@ObjectLink` | `@Param`（对象是 `@ObservedV2`） | 读 `@Trace` 字段即自动订阅，不需要专门绑定 |
| `@Observed` | `@ObservedV2` + 逐字段 `@Trace` | **漏标一个字段 = 静默冻结**，不会编译报错 |
| `@Watch` | `@Monitor` | 装饰的是处理方法，不是成员（坑 20） |
| `@StorageProp` / `@StorageLink` | `@ObservedV2` 单例 | V2 里非法，报 10905339（坑 18） |
| 手写 `recompute()` | `@Computed` getter | 追踪得到嵌套 `@Trace`（坑 22） |

迁移中另外两条硬规则：普通成员**不能**被父组件初始化（报 10905324，坑 3）；
`@Trace` 字段**不能**直接 `JSON.stringify`（会写成 `__ob_` 前缀，坑 19）。

## 几个容易踩的坑

1. `Path.commands` 单位是 **px**，`Shape.viewPort` 是 **vp**；`Glyph` 已按密度换算，改图标时别丢。
2. ArkUI `Scroll` 在内容比视口短时会把内容居中，所以每个页面的滚动内容都加了
   `.constraintSize({ minHeight: this.screenHeight })`。
3. 组件入参**必须显式声明装饰器**：值是 `@Param`，回调是 `@Event`。V2 比 V1 更严 ——
   没有装饰器的**普通成员父组件根本传不进来**，编译直接报 10905324
   `The 'regular' property 'x' in the custom component 'Y' cannot be initialized here`。
   加一个入参时先想清楚它是「值」还是「回调」。迁移时这条是靠编译器逐条报错收敛完的。
4. **镜像一行不要用 `Row.reverse()` 了事**：它把每个子节点都翻过去，`SectionHead` 的「0 张」会被翻到标题
   前面。`SectionHead` 因此拆成 `title()` / `actions()` 两个 `@Builder`，镜像时只换这两块的位置，
   操作组内部顺序不变。只有底部选择条 `selectionDock()` 用 `reverse`（要的就是下载按钮整体换边）。
5. **防窥保护在不支持 syscap 的设备上直接调 `dlpAntiPeep` 会抛异常把应用冲崩**，不是返回失败。
   任何调用前都必须过 `canIUse('SystemCapability.Security.DlpAntiPeep')`；`service/AntiPeep.ets`
   已统一守卫，界面不要绕开它直接碰 kit。另外页面销毁必须 `off('dlpAntiPeep')`，否则回调会打到
   已销毁的组件上（`DeviceViewModel.stop()` 里先 `detach()` 再 `stop()`，由 `Index.aboutToDisappear` 调）。
6. **`Scroll.onDidScroll` 回调里的两个 offset 是「这一帧的增量」，不是当前总偏移。** 真机实测一次滑动里
   回调出 0.37 / 0.36 / 0.33… 这种小数值，拿去比阈值永远是 false（返回顶部按钮永远不出现）。
   总偏移只能读 `Scroller.currentOffset().yOffset`，见各 ViewModel 的 `markScrolled()`。
7. **写用户目录（下载位置 → 自定义目录）**：`fs.openSync('file://docs/…/x.png', CREATE)` 会 ENOENT，
   必须先 `new fileUri.FileUri(uri).path` 换成真实路径；同名探测不要用 `accessSync`（会把不存在的文件
   报成存在，序号一路虚跳），用 `openSync(READ_ONLY)`；平台通常**拒绝持久化用户目录授权**
   （`URI forbid to be persisted!`），所以 `rearmFolder()` 失败时要退回「应用文件」并在设置页说明。
   细节都在 `service/FileActions.ets`。
8. **存相册不要用 `photoAccessHelper.createAsset`**：它要 `WRITE_IMAGEVIDEO`（system_basic，
   证书 allowed-acls 里得有，否则装不上），本应用没有，真机上是 `Permission denied / 201`。
   免权限路径是 `showAssetsCreationDialog`（可一次多张，只弹一次确认），见 `FileActions.saveImagesToGallery`。
9. **原生 `Select` 被点选后会自己改显示文字**，父组件若最终没接受这次选择（选「自定义目录」在目录
   选择器里取消），只改状态刷不回去 —— 胶囊会停在用户点过的那一项上（模拟器实测：说明文字已经回到
   「应用文件 · 图片与压缩包分开存放」，胶囊却写着「自定义目录」）。这种分支要把
   `SettingSelect.revision` +1 让控件重建一次。
   **两个前提缺一不可**：
   - `revision` 必须真的出现在 `build()` 里 —— ArkUI V1 按「哪个元素读了哪个状态变量」标记脏元素，
     没人读的 `@Param` 变化不会重跑 build。早先只在组件里声明并赋值、build 里从不引用它，
     所以这个「重建」一次都没发生过。
   - 重建要落到**换节点**上。现在用 `if (this.revision % 2 === 0) { this.control() } else { this.control() }`
     两个分支共用一个 `@Builder`：分支切换时 ArkUI 销毁旧 `Select`、建新的，`value(label)` 才重新落回。
     （也试过 `.key('...' + revision)`：效果相同，但编译器 Warn
     「'key' can only be used for testing directories」—— 那是测试框架用来定位节点的 API，不该放在生产路径。）
10. **`CapsuleSegmentButtonV2` 不吃通用属性，也不按内容排布**（现在全应用只经
    `view/AppSegmentButton.ets` 使用它，调用方传 `labels` + `selectedIndex` + `SegmentConfig`）：
    - 它内部把宽度**撑满父容器**，外面套一层自适应宽度的 `Row` 也没用，想要设计稿的窄胶囊只能
      自己算宽度再把外层容器钉死（`segmentCapsuleWidth()`，作用在组件自己的 `Column` 上）；
    - 它内部还把可用宽度**按项数平分**，所以宽度得按*最宽*的标签算 —— 按各项内容求和会让
      「压缩包」被截成「压…」；
    - `itemSelectedBackgroundColor` / `itemSelectedFontColor` **不能因为开了 `backgroundSystemMaterial`
      就留空**：材质只管组件背景板，选中项会掉回系统默认（蓝色药丸 + 近黑字）。两个颜色要按设计稿写死；
    - 内容区中的分段控件（页面正文、弹层内容）官方不渲染组件级沉浸材质，
      此控件一律走不透明兜底；只有标题栏、底栏等生效区域才传 `material: true`；
    - **5 项以上用 `config.compact`（11fp / 每项内边距 4）并全宽等分**，不要用
      `segmentCapsuleWidth()` 算定宽 —— 5 项 × 12fp 约 430vp，超出 328vp 内容宽会被等分截字；
      组件本身不滚动，别指望把它塞进横向 `Scroll`。
    细节见 README「分段控件（`view/AppSegmentButton.ets`）」。
11. **`@Component` 的成员名不能和通用属性重名**。给预览页加「第几张 / 共几张」时写了
   `private position(): string`，编译报 `Property 'position' in type 'ImageViewer' is not assignable to
   the same property in base type 'CustomComponent'` —— `position` / `width` / `height` / `opacity` /
   `scale` / `visibility` 这些都是通用属性名，撞上就编译不过。换成领域内的名字（实际用的
   `slideCounter()`）。同类坑还有 `@State opacity`、`@State scale`；加实况照片时又踩了一次：
   `@Prop motionPath: string` 撞上路径动画的 `.motionPath(value: MotionPathOptions)`，
   所以那对入参叫 `stillFile` / `motionFile`。
12. **`ForEach` 的 key 别把「会变的选中状态」拼进去**：每点一次选中就把磁贴整块销毁重建
   （`Thumb` 里的 `Image` 跟着重下、重解码 → **闪**）。key 用「实例身份」（`PictureItem.uid`），
   选中态交给 `@Trace` 原地刷新。详见 README「发现页图片网格的选中态（不要重建磁贴）」。
   （V1 时代这条还有后半句 —— 「改完 `selected` 再 `this.pictures = this.pictures.slice()`
   会把 `@ObjectLink` 的通知掐断」；V2 的 `@Trace` 是**字段级**依赖，数组整体赋值照常通知，
   后半句不再成立。见坑 13。）
13. （**V1 历史，V2 下已不存在，留作背景**）**改选中态时，必须写「父组件自己数组里的那个引用」**。
   这条是**真机上踩出来**的，而且很反直觉：磁贴点击时把 `this.picture` 回传给父组件、
   父组件在这个引用上写 `selected` —— 值**会**变（`selectedTotal` 跟着算对、头部计数与下载条都正确），
   但 `@ObjectLink` 的通知**发不出去**，磁贴自己的已选蒙层会「差一拍」：点一下取消勾选，
   蓝框和勾还留在屏幕上（要等下一次别的写入才刷掉）。同一时刻点「清空」（父组件遍历
   `this.pictures` 里的元素去写）蒙层却立刻消失 —— 两条路径的差别就在这里。
   当时的做法：子组件只回传 `uid`，父组件用 `pictures.find(uid)` **再取一次那个引用**去写。
   V2 的 `@Trace` 按字段记录依赖、不挑引用从哪来，所以这条连同它的修法都不再是必需的；
   `DiscoverViewModel.togglePicture(uid)` 保留 uid 形式只是为了边界清楚 —— 子组件只报「哪一个」，
   由持有列表的一方去查去改，不把模型引用递来递去。
14. **动图（GIF / WebP）没有「只播首帧」的开关**：ArkUI 的 `Image` 一旦看到动图就会自己播，
   组件可见即动。图库格子要静态首帧，只能自己解码第 0 帧成 `PixelMap` 再画（`service/StillFrames.ets`）。
   「是不是动图」必须**读文件头**判断（`service/MediaFormat.ets`），不能只看扩展名 ——
   单帧 GIF / 静态 WebP 都很常见。首帧解码要封顶尺寸（现在 512）并按路径缓存，
   否则一张 1080p 动图一帧就是 8 MB，几十个格子能把内存吃穿。
15. **实况照片（`.livp`）解包有两个平台硬约束**：`zlib.decompressFile` 的入参**扩展名必须是 `.zip`**
   （所以先复制成 `<目录>.zip` 再解、解完即删），且**输出目录必须已存在**（`mkdirSync` 先建）。
   解出来的目录按**下载记录 id** 命名，改名才不会连累它。
16. **`MovingPhotoView` 必须显式开播**：`.autoPlay(true)` 在真机（PLR-AL00，HarmonyOS 7）上不会让画面动起来，
   表现是「停在封面上一动不动」，看起来像一张静态图、也没有任何报错。要在 `onPrepared` 里
   `controller.startPlayback()`（`MovingPhotoViewController`），另外 `.onError` 要有降级文案 ——
   设备解码不了这段 MOV / HEVC 时同样不会抛异常，只会静静停住。
17. **`view/Thumb.ets` 中的 `Thumb` 是唯一直接调 `service/StillFrames` 的展示组件**：首帧是「逐文件、逐格子」的决定，
   放到 ViewModel 里预计算会把不可序列化的 `PixelMap` 塞进状态。别的展示组件仍然只吃模型字段。
   另外 `PixelMap` **不能用 `@Prop` 传**（对象类型会走深拷贝），句柄会被拷坏 ——
   `LivePhotoSlide` 因此由自己 `LivePhoto.load()`，而不是让预览页把 `MovingPhoto` 传下来。

18. **`@StorageProp` / `@StorageLink` 在 V2 里非法**（报 10905339
   `The '@StorageProp' decorator can only be used in a 'struct' decorated with '@Component'`）。
   全局安全区/键盘高度改成一个 `@ObservedV2` 单例：`theme/Metrics.ets` 的 `SCREEN_INSETS`
   （字段标 `@Trace`），`EntryAbility` 直接写、组件在 build 里读，**不需要层层透传** ——
   这正是当初改用全局态的理由，V2 用单例把它做干净了。迁移期曾让 AppStorage 与单例双写，
   现在 AppStorage 那半边已删（已无读者）。注意单例必须**在 `onWindowStageCreate` 里尽早写**，
   否则首帧拿到的是 0（V2 会在写入后自动重刷，所以只是首帧闪一下）。
19. **V2 的 `@Trace` 字段不能直接 `JSON.stringify`**（本轮最贵的一课）：
   观察代理把它们实现成**非普通可枚举属性**，序列化会写成 `__ob_id` / `__ob_name` / `__ob_size`，
   而读侧读的是 `id` / `name` / `size` —— **记录会在下次启动时静默变成空白**（名字空、大小 0），
   而且再写一次盘真值就没了。真机实测：6 条下载记录全空。
   落盘一律走 `StoreState.serialize()` 的**显式线格式**（一组无装饰器的 DTO 类，写出去的名字自己定）；
   单测 `serialize_then_parse_keeps_every_field` 断言线格式里不出现 `__ob_` 且字段往返一致。
   **不要**用 `UIUtils.getTarget()` 解代理：那是 `@kit.ArkUI` 的界面 API，持久化属于 service 层，
   分层规则不允许反向依赖界面。
20. **`@Watch` → `@Monitor`，而且 `@Monitor` 装饰的是「处理方法」不是成员**：
   `@Monitor('src') private onSourceChanged(monitor: IMonitor): void { … }`
   （`IMonitor` 是全局类型，不需要 import）。
21. **`@Link` 在 V2 里没有对应物**：改成 `@Param` + `@Event`，由持有状态的一方改自己再传下来。
   `ImageViewer` 的 `slides` / `index` 就是这样：Swiper 的 `onChange` 通过 `onIndexChange` 回写，
   预览页改自己的 `@Local`。
22. **`@Computed` 追踪得到嵌套 `@Trace`**（真机验证过）：`selectedTotal` 从 `item.selected` 派生、
   任务列表从 `item.status` 派生、图库统计从 `item.size` / `auxSize` 派生，嵌套字段一变就自动重算。
   于是 VM 里的手写 `recompute()` 全部删掉，`sync()` 只负责把商店的数组拉成本地镜像。
23. **`AppSheet` 是满屏宿主层，不能当自动高度容器的直接子节点**：它的根节点是
    `.width('100%').height('100%')`，百分比高度在**没设高度**的父容器里会回退到「可用空间的尺寸」，
   于是父容器跟着被撑成全屏。真机现象：发现页结果页选中一张图后，底部选择条（`SelectionDock`）
   被 `Stack` 默认的 `Center` 顶到屏幕中线、压住「文件命名 / 预计文件名」，而且这层满屏节点
   （`HitTestMode.Default`）把 `Scroll` 的触摸全部吃掉 —— **页面滑不动**。
   修法：把它放在满屏 `Stack` 里（Index / Viewer / ImageEditor / PreviewTools / Cards / LibraryScreen
   都是这样），或者用 `.width(0).height(0)` 的宿主包裹后挂载（`SelectionDock` 的写法），
   让 `bindSheet` 的锚点不参与布局。**不要**把 `AppSheet` 放进 `Column`/`Row`/自动高度 `Stack`。


## 构建与测试

宿主全量回归统一使用 `npm ci --ignore-scripts && npm test`，固定 TypeScript 版本，无需 DevEco。
`npm run benchmark` 输出 1000 条记录的宿主算法/序列化基准；不等同设备帧时间或内存结论。

```bash
./scripts/build.sh assembleHap            # 主包（改 .ets 后至少跑这个）
./scripts/device.sh install|launch|shot|tap|swipe [目标]   # 默认真机；模拟器传 127.0.0.1:5555
```

**单测可以真的在设备上跑**（`assembleHap` 只编主包，不会编译 ohosTest，所以别以为改了纯函数就没法验证）：

```bash
DEVECO=/Applications/DevEco-Studio.app
export DEVECO_SDK_HOME="$DEVECO/Contents/sdk" JAVA_HOME="$DEVECO/Contents/jbr/Contents/Home" PATH="$JAVA_HOME/bin:$PATH"
node "$DEVECO/Contents/tools/hvigor/bin/hvigorw.js" assembleHap \
  -p module=entry@ohosTest -p product=default --no-daemon       # 编测试包（顺带会类型检查 src/main/ets）
hdc -t 127.0.0.1:5555 install -r entry/build/default/outputs/ohosTest/entry-ohosTest-signed.hap
hdc -t 127.0.0.1:5555 shell "aa test -b com.example.imagedownloader -m entry_test \
  -s unittest OpenHarmonyTestRunner -s timeout 60000"
# 末行看：OHOS_REPORT_RESULT: stream=Tests run: N, Failure: 0, Error: 0, Pass: N
```

用例在 `entry/src/ohosTest/ets/test/DownloadStore.test.ets`，入口是 `List.test.ets`。
**动 `Naming` / `StoreState` / `SettingsOptions` 的归一逻辑后一定要跑一遍** —— 这些是纯函数，
搬动位置最容易悄悄改掉边界行为（`test/` 里的 describe 名就写着被测对象）。

**设备测试跑完后要卸载测试模块**：`entry_test` 的 `TestAbility` 会在 `testability/pages/Index.ets`
加载测试页（模板文案是 `Hello World`）；如果测试 HAP 一直装着，残留的测试任务可能被冷启动带到前台，
看起来像应用自己的页面。验收结束后执行：

```bash
hdc -t <target> shell "bm uninstall -n com.example.imagedownloader -m entry_test -k"
hdc -t <target> shell "aa force-stop com.example.imagedownloader"
hdc -t <target> shell "aa start -b com.example.imagedownloader -a EntryAbility"
```

确认 `bm dump -n com.example.imagedownloader` 里只剩生产 `entry`，冷启动显示发现页而不是 Hello World。
下次要跑 `ohosTest` 前再安装测试包即可。

### 真机验证基线（HUAWEI Mate 70 Pro / PLR-AL00 / API 26 / 1316×2832）

走 `DEVICE_TARGET=<设备>:<端口> ./scripts/device.sh <cmd>`；不设 `DEVICE_TARGET` 就落到模拟器
（`127.0.0.1:5555`）。**仓库里不写任何设备地址**。下面这份基线是在一台 HUAWEI Mate 70 Pro 上跑的：

- 主包与测试包都能用现有调试签名装上（两条 `system_basic` 权限的 ACL 已就位）；
- 单测 **78/78 通过**（迁移到 V2 后又跑了一遍，含新增的落盘往返用例；后来加「原图优先」的候选
  采集 / 择优 / 站点尺寸表时又加了一组用例，此数在模拟器 `127.0.0.1:5555` 上复测，真机未重跑）；
- **两个传感器特性在这台机器上都真的生效**：设置页「防窥保护」显示「已接入 · 检测到窥视时立即隐藏内容」，
  「智感握姿」显示「已接入 · 主操作跟随握持手」—— 也就是说 `dlpAntiPeep` 订阅与
  motion 握持手订阅都成功，模拟器上验不了这两条。**这两行现在都不弹 Toast**：握姿三条提示
  （已开启 / 已关闭 / 未生效）已改成常驻 aux，见 `SettingsScreen.gripHint()`。
- **智感握姿的三档已在真机上实测**（用户配合握持，`uitest dumpLayout` 逐帧判读）：

  | 握持 | 胶囊 | 镜像（`gripLeft()`） |
  |---|---|---|
  | 左手 | `握姿 · 左手` | ✅ 标题在右、`全选/反选/清空` 在左；下载条整体换边 |
  | 右手 | `握姿 · 右手` | ❌ 默认排布 |
  | 平放桌面（未握持） | **整颗消失**（设计上不显示「未握持 / 识别中」） | ❌ 默认排布 |

  判读靠**坐标**而不是肉眼：镜像时 `全选` 的 x 从 940 变到 52，标题 x 从 52 变到 792。
- 下载 → 相册投递会真的弹出系统「允许…保存 N 张图片?」，点「禁止」后设置页**不会**留下失败说明
  （`outcome.cancelled` 不算失败）；
- 大图预览、删除确认框、四个页签在 1316×2832 这个比例下都正常。
- **V2 迁移后又跑了一遍全量回归**：标题 `发现` 仍是 `[47,171][202,278]`（安全区改成单例、并撤掉
  AppStorage 双写之后依然逐像素一致）、四个页签与图库角标、设置页十行与两行 aux、下拉选深色并落盘、
  磁贴选中切换（计数 / 下载条 / 蒙层）、完整下载链路、`@Computed` 派生量（图库 `5 张图片 · 20.5 MB`、
  任务「已结束」6 条、选中计数跟着嵌套 `item.selected` 走）全部正常；单测 67/67（GUI 回归当次；
  后来补了候选用例，当前总数 78，见上）。

**还没在真机上验的**：`Delivery.stop()`（退出时取消待弹的系统框）要在 800ms 窗口内 force-stop，
时序不稳，只有代码走查；「双手握持」那一档（`握姿 · 双手`）没实测（与右手同属「不镜像」分支）。

## 签名 / 权限

**防窥保护和后台下载进度浮窗均需要证书 ACL。** 判据是 `PermissionDefinitions.json` 里的
`availableLevel`：高于普通应用（`system_basic` / `system_core`）的，声明完还得让证书
`allowed-acls` 带上它，否则 `hdc install` 直接失败（`code:9568289 … grant request permissions failed`），
表现是"改完装不上"，很容易误判成代码问题。

| 权限 | grantMode | availableLevel | 要不要 ACL |
|------|-----------|----------------|-----------|
| `ohos.permission.DLP_GET_HIDE_STATUS` | `system_grant` | `system_basic` | **要**（**没有授权框**，最容易漏）|
| `ohos.permission.FLOAT_VIEW` | `user_grant` | `system_basic` | **要**，仅打开下载进度浮窗时请求 |
| `ohos.permission.DETECT_GESTURE` | `system_grant` | `normal` | 不要 |
| `ohos.permission.FILE_ACCESS_PERSIST` | `system_grant` | `normal` | 不要（`fileShare.persistPermission` / `activatePermission` 用）|
| `ohos.permission.INTERNET` | `system_grant` | `normal` | 不要 |

`DLP_GET_HIDE_STATUS` 是防窥保护用的：`system_grant` 让人以为"装机即授予、不用管签名"，但
`availableLevel` 仍是 `system_basic`，漏了 ACL 一样装不上。实测现象：

```
msg:error: failed to install bundle. code:9568289 error: install failed due to grant request permissions failed.
PermissionName: ohos.permission.DLP_GET_HIDE_STATUS
```

补 ACL 的两条路（都已在本机验证过可行/不可行）：

1. DevEco Studio → Project Structure → Signing Configs → 重新自动签名；
2. 命令行 `devecocli signature generate --force`（`~/.cache/deveco/bin/devecocli`）——
   但它要求 `devecocli auth status` 已登录，未登录会直接拒绝。

查当前 profile 用：

```bash
openssl cms -inform DER -in ~/.ohos/config/<xxx>.p7b -verify -noverify | python3 -m json.tool
```

往 `requestPermissions` 里加权限前先查一下
`$DEVECO_SDK_HOME/default/openharmony/toolchains/lib/PermissionDefinitions.json` 里的
`grantMode` / `availableLevel`，别把 normal 权限当成需要 ACL 的来排查。

## Invariants (do NOT change)

- `module.json5`: `module.type` = `"entry"`, `module.mainElement` = `"EntryAbility"`
- `module.json5`: `abilities[0].skills` 保留 `entity.system.home` + `ohos.want.action.home`
- `EntryAbility.ets` 继承 `UIAbility`；`entry/build-profile.json5`: `apiType` = `"stageMode"`
