# ImageDownloader 的 MVVM 边界

应用使用 ArkUI V2：页面和组件用 `@ComponentV2`、`@Local`、`@Param`、`@Event`，可观察业务状态用 `@ObservedV2`、`@Trace`。不为 MVVM 改换状态管理范式。

| 层 | 位置 | 职责 |
| --- | --- | --- |
| View | `pages/`、`view/` | 绘制、触摸与手势、弹窗、导航、组件生命周期；向 ViewModel 传递用户动作 |
| ViewModel | `viewmodel/` | 页面状态、派生展示数据、下载与图库动作、异步结果归属和取消 |
| Model | `model/` | 图片、下载任务、预览页与编辑文档等数据结构 |
| Service | `service/` | 网络、文件、系统相册、媒体编解码、持久化和可复用工作流 |

主页面 `Index` 是组合根，仅持有 `ShellViewModel` 并转发 `onPageShow/onPageHide/onBackPress`。壳层状态、五个 ViewModel 装配、Store/分享/Widget 订阅、导航栈、提示与返回链在 `viewmodel/ShellViewModel.ets`；HdsNavigation / HdsTabs 组合、根标题与目的地分发在 `view/shell/ShellRoot.ets`，四个主栏目在 `view/shell/ShellTabs.ets`，根级浮层在 `view/shell/ShellOverlays.ets`。全屏子页面由同一 HdsNavigation / NavPathStack 管理，目的地的 HdsNavDestination、标题与工具栏配置在 `view/shell/ShellDestinations.ets`，根标题内容在 `view/shell/RootTitles.ets`，HDS 材质样式在 `view/shell/ShellStyle.ets`。大图目的地由 `ViewerViewModel` 管理列表顺序、文件可用性及操作；详情工具面板由 `PreviewToolsViewModel` 管理元数据、收藏、标签、识别和超分；双图对比加载由 `ComparisonPaneViewModel` 管理；动图当前帧导出由 `FrameSaveViewModel` 管理。编辑目的地的原图校验与副本登记由 `ImageEditorWorkflow` 完成。Viewer / ImageEditor 中保留的 `@Entry` 仅供测试控制器直开复用同一内容组件。

View 可以直接使用显示专用的原生句柄和效果服务，例如 PixelMap 解码、动态照片播放、系统栏、屏幕方向及 UI 弹窗。这些对象与组件生命周期绑定，不应被当作可复制的业务模型。View 不直接修改下载队列、图库目录或文件；业务结果通过 ViewModel 的状态、返回值或 UI 端口反馈。

文件可用性统一由 `service/DownloadAvailability` 计算。图库 ViewModel 在记录路径/状态变化或重返图库时读取快照，高频进度复用缓存，行模型携带缺失与恢复状态；`ShotTile` 只展示入参，不在渲染过程中检查文件。预览把同一份文件快照纳入内容签名，并在页面重新显示时刷新，避免操作状态与图片源分离。

发现页与图库共用 `util/ScrollAnchor` 的恢复控制器，数据源通过 `ScrollAnchorSource` 提供稳定 key。控制器负责合并连续重排、执行前重新定位及取消过期回调；页面隐藏、切换或销毁时取消恢复。

常驻提示的系统弹窗请求串行执行，替换、暂停、关闭和重排会使旧请求失效。过期请求返回后关闭其弹窗，再按最新状态决定是否重开；过期失败不得弹出兜底提示。

发现页惰性数据源在稳定 key 下只刷新表头和实例/位置确有变化的行；图片字段由可观察模型直接更新，不为每次下载通知重绑所有磁贴。批量排重与发现角标共用 DownloadPresenceIndex 的来源规则，避免每张图片全表扫描。

下载通知通过 `StoreChange` 区分内容、字节进度、提示和设置写入结果。内容变化执行完整同步；字节进度只读取缓存的活动任务更新摘要，不遍历历史、不重建列表行或图库。预览换图只检查目标文件，页面重新显示或内容变化仍执行完整校验。

`StatePersistence` 负责状态文件的原子替换。商店提供显式线格式快照，关键操作同步保存并据返回值提交或回滚；进度异步 IO 使用单个写入队列，只保留最新等待快照。同步保存使旧进度失效，版本检查与最终同步改名不可被 await 分隔。退出仍同步提交最新状态。

`DownloadRetryPolicy` 只负责重试资格和重置字段，原生任务取消、清理与泵队列保持在商店，避免页面复制规则。首帧缓存保持在显示服务，Thumb 在生命周期内 retain/release；64 条/16 MiB 为非在用缓存预算，可见句柄不会为满足预算而提前释放。

宿主测试统一通过 `scripts/lib/arkts-test-loader.cjs` 加载 ArkTS 逻辑。上述状态时序由 `scripts/test-state-consistency.cjs`、MVVM 与图库专项测试覆盖。

修改 ViewModel 时，先处理异步结果的代际检查和销毁后的回调，再运行：

```bash
npm ci --ignore-scripts
npm test
./scripts/build.sh assembleHap --mode module -p module=entry@default -p buildMode=debug
```

构建与离线测试不能证明设备上的弹窗、手势和媒体解码行为；这些交互需另做模拟器或真机验收。
