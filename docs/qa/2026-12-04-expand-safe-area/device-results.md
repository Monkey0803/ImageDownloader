# expandSafeArea 设备验证

状态：模拟器范围验收通过。最终交付为 candidate7；下文区分主体矩阵与最终包复验，不将未覆盖的真机、横屏或媒体功能写成通过。

## 设备与方法

使用本轮独占模拟器，未操作已有 5555/5557 会话：

| 实例 | HDC | UIContext 运行时窗口 |
|---|---|---|
| Codex_ImageDownloader_Hds320_20261203 | 127.0.0.1:5561 | 320 × 720vp，3px/vp |
| Codex_ImageDownloader_Hds360_20261203 | 127.0.0.1:5565 | 360 × 720vp，3px/vp |
| Codex_ImageDownloader_Hds600_20261203 | 127.0.0.1:5559 | 600 × 800vp，2px/vp |
| Codex_ImageDownloader_Hds840_20261203 | 127.0.0.1:5563 | 840 × 900vp，2px/vp |

通过 HDC、现有 PreviewGestureRunner/UiWindowControl、uitest hierarchy、系统截图及 WindowManagerService 读数交叉检查。新测试模块只读 isLayoutFullScreen；换主包后 force-stop 冷启。截图与 JSON 保存于 `.screenshots/expand-safe-area-20261204/` 各宽度目录。截图必须查看真实图像，树只用于量化，不把 success 回包作为页面已打开的证明。

320/600 仅生成带 run 标记的六份 QA 媒体，初始 inspect 为空；未保存编辑副本。360/840 使用原空数据根页。真机、横屏、分屏、键盘与硬件材质本轮尚未验证。

## 包与阶段

- baseline：上轮 final7，main SHA256 `553283d7a4be756c3e7813463b64b1817028962e7f8f4feb9fbd5018bf2960bf`。配新只读 test 后 320/600 冷启回读 `layoutFullScreen=true`。
- candidate3：移除窗口全屏接口，冷启 320/600 回读 `layoutFullScreen=false`。发现根 HDS 重复 safeTop，及 Editor 工具区下溢，未通过。
- candidate4：根 HDS avoidLayoutSafeArea=false。600 默认/1.3/2 根页面采样恢复；编辑器未包含修正。
- candidate5：main SHA256 `af48c96865d30a0a3a0364bcf5aaabe923c5d81d4829b6330ab283f6258722db`。根 HDS 修正及 Editor 实测 Column 高度/窗口坐标换算。完成根12格与Editor6格主体矩阵，最终由candidate7补测启动、批量子页及关键Editor场景。

## 已定位并修复的回归

candidate3 普通窗口中主标题仍重复避让 39vp。320 设置 TitleBar 下沿从 y285 增至402，外观仍在285；600 从190增至268，外观仍190。图库 Search 与日期亦重叠。candidate4 600 默认恢复与 baseline 相同：TitleBar `[0,78][1200,414]`、Search `[32,286][1168,366]`、今天 `[36,430][101,474]`。实际图像确认重叠消失。

candidate3 Editor 内 Column 仍是扣除系统栏后的布局，画布却按 fullWindow 算高度：320 footer origBounds 1917..2277 超出内 Column 下沿2076；600 为1438..1678超出1544。1:1 位于系统手势条，点击同时触发系统小艺提示；已取消，未授权或保存。

candidate5 默认真实图库 → Viewer → info → 工具 → 编辑副本已验证：

| 宽度 | 返回文字 y | 画布容器 y | footer 实际 y | 原比例文字 y | 手势区起点 |
|---|---|---|---|---|---|
| 320 | 174..228 | 273..1776 | 1800..2076 | 1977..2031 | 2076 |
| 600 | 116..152 | 182..1344 | 1360..1544 | 1478..1514 | 1544 |

1:1 实际点击后出现方形裁剪且保存副本激活，无系统手势提示；随后原比例、返回、放弃修改、返回图库完成，未保存。主内容原点恢复 baseline，工具区止于实际安全区。证据：`320/candidate5-real-f1-editor-{stable,square,reset,discarded}.jpeg` 与 600 同名文件。

## 测试控制边界

少数冷启发生 GetCurrentTopAbility failed、锁屏启动失败或过渡帧；保留失败记录，稳定重试不计为产品缺陷。新 aa test 会重置应用字号，ui-open 回读必须检查实际 fontScale，不能沿用上一条 configure 的标签。shell 可读 app cache 但 file send 写入拒绝，故目前使用 startup command。

Viewer 上方系统多任务胶囊也在 Button 树中，早期匹配最左按钮误开系统窗口菜单；已改为过滤应用按钮尺寸。此类失败保留，不计作 Editor 入口故障。

## 根页最终候选矩阵

candidate5 四根页（发现、任务、图库、设置）均已完成默认、1.3、2 字号采样；320 默认采用 `candidate5-warm-f10-*` 稳定重试，其他采用 `candidate5-f{10,13,20}-*`。

| UIContext 宽度 | 默认 | 1.3 | 2 | 窗口属性 |
|---|---|---|---|---|
| 320vp | 四页通过 | 四页通过 | 四页通过 | layoutFullScreen=false |
| 360vp | 四页通过 | 四页通过 | 四页通过 | layoutFullScreen=false |
| 600vp | 四页通过 | 四页通过 | 四页通过 | layoutFullScreen=false |
| 840vp | 四页通过 | 四页通过 | 四页通过 | layoutFullScreen=false |

320/600 × 默认/2 × 四页共 16 组，与同数据 baseline 的 Navigation、TitleBar、TabBar、Search、外观/今天位置完全相同，见 `geometry-comparison.json`。无新增 safeTop/safeBottom 重复避让；标题、图库分段/Select/Search、底栏关键操作可见。实际查看代表截图：320 默认设置及2x图库、360 1.3任务及2x图库、600默认图库及1.3设置、840 1.3发现及2x设置。

设置标题墨迹像素测量在层级标题 ROI 内取 RGB 各通道均小于100的像素包围盒，默认/1.3/2：320/360 为114×53、148×71、228×108px；600/840 为76×36、98×47、152×72px。字号实际增长，非只读配置；行高分别84/109/168和56/73/112px。见 `title-font-sizes.json`。

840/2x 深色、材质关闭图库已实际查看，背景连续覆盖状态栏/手势区，无浅色缝；完成后恢复跟随系统/材质开启，层级确认。硬件玻璃质感未由模拟器证明。

SafeAreaController 冷启日志在320/600各有两条早期 refresh failed，相隔约30–40ms。稳定根几何恢复baseline，状态39vp/底部手势28vp非零，未见稳定Insets丢失；日志保留 `candidate5-safearea-hilog.txt`。不将启动期错误描述成全程无错误。

## Editor 三字号与系统栏切换

candidate5 的 320/600 默认、1.3、2 六格均从稳定图库实际打开第一份自有PNG → Viewer → 应用info → 工具 → 编辑副本。每格都实际点1:1，观察裁剪边界变方形/保存按钮激活，再点原比例、返回、放弃修改、Viewer返回图库。未保存文件。各格 square 截图已实际查看。

| 宽度 | 字号 | footer y | 原比例文字 y | 文字行高px |
|---|---|---|---|---|
| 320 | 1 | 1800..2076 | 1977..2031 | 54 |
| 320 | 1.3 | 1800..2076 | 1969..2039 | 70 |
| 320 | 2 | 1764..2076 | 1932..2040 | 108 |
| 600 | 1 | 1360..1544 | 1478..1514 | 36 |
| 600 | 1.3 | 1360..1544 | 1473..1520 | 47 |
| 600 | 2 | 1336..1544 | 1448..1520 | 72 |

footer 下沿分别2076/1544，严格在系统手势区上沿。Viewer图证显示系统栏隐藏，Editor图证与WM显示恢复，返回Viewer再隐藏、返回根页恢复。320放大字号标题与返回/保存重排为两行，不裁切。

## 批量链接子页补查

360/2x 同字号对照确认 candidate5 子页仍多避让39vp：baseline TitleBar117..285、主标题138..208、Paste321..441、TextArea477..927；candidate5 对应117..402、255..325、438..558、594..1044，均下移117px。虽未重叠，但可用内容减少39vp，已反馈主实现代理，已由candidate7修复并复验，见下节。证据 `360/before-f2-batch.{jpeg,json}`、`360/candidate5-f2-batch.{jpeg,json}`。

媒体校验仅包括这份PNG的预览/编辑布局与无保存退出。缩放、滑图、GIF/实况播放、HDR、编辑保存、系统相册交付未在本次改动后完整验证，不引用上轮结果冒充通过。

## 最终 candidate7 复验

主包 SHA256 `4d75853ae1f0ac810b7d5c1af4e62a42a240d16f140d2a3fdaa64365ff8af64e`；测试包 `d1f0cb0d956953265e2c8c0d293e0c71b593d8bd5b85cf1ad1f2f832955758d1`，安装前已核对归档哈希。candidate6未作为验收包。

- 320/600 冷启回读 layoutFullScreen=false，稳定系统栏避让仍为39/28vp。启动后查询SafeAreaController日志及当前进程PID均未观察到refresh failed，见 `candidate7-cold-safearea-hilog.txt`、`candidate7-safearea-all-ringbuffer.txt`。candidate5的早期失败日志保留为阶段证据，已由最终attach时机修正替代。
- 320/600 2x根四页的8组最终边界与baseline完全相同，见 `final7-geometry-comparison.json`。
- 320/600 2x再次实际执行完整Viewer→Editor、1:1点击、原比例、放弃、返回Viewer、返回图库，均通过。已查看 `candidate7-real-f2-editor-square.jpeg`；画布、ratio、footer与candidate5同场景相同，工具区不进入手势条。
- 360/2x批量子页最终TitleBar117..285、标题138..208、Paste321..441、TextArea477..927，与baseline恢复一致。已查看 `360/candidate7-f2-batch.jpeg`。未输入链接、未发起解析或网络下载。
- 360最终测试包原生全套 **209/209通过，0失败、0错误**，耗时1494ms，日志 `360/candidate7-native-tests.log`。
- 840恢复默认字号后安装最终主包并冷启留存 `840/cleanup-final7-main.{jpeg,json}`。该宽度的完整三字号矩阵来自candidate5，未重跑最终包全部矩阵。

本次已观察的根标题重复避让、Editor工具区下溢、批量子页重复避让均已关闭，没有剩余已观察的实际缺陷。短窗口/悬停折叠工具cap只由宿主几何检查覆盖，未取得本轮实际短窗/折叠设备证据；真机材质、防窥、横屏、分屏、键盘和完整媒体功能仍未验证。

## 清理

320/600按本轮run manifest精确清除各六份QA媒体，cleanup后inspect均为ids=[]、batches=0、settled=true。360/840未准备媒体，最终inspect仍空；未对无manifest设备执行清理文件操作。各机恢复fontScale=1，840另已恢复原跟随系统主题/材质开启。只卸载entry_test测试模块，保留主应用和其设置；最终主包保留candidate7。本轮未设置屏幕超时覆盖。

仅停止本轮独占的四个精确实例 `Codex_ImageDownloader_Hds{320,360,600,840}_20261203`；未操作5555/5557等已有会话。设备状态与各宽度cleanup日志保存在证据根目录。
