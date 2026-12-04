# HdsNavigation 模拟器验证记录

## 环境与包身份

2026-12-03 使用 `device-interaction` 技能执行。会话没有提供 DeviceInteraction 专用 MCP，改用本机 HDC、官方 Emulator CLI、现有 ohosTest `PreviewGestureRunner` / `UiWindowControl`。只操作本轮新建的 `Codex_ImageDownloader_Hds{320,360,600,840}_20261203` 四个独占实例，没有操作既有 RSS 等实例。真机原地址 `10.155.89.11:45679` 只读查询返回 Device not found，未重连、安装或改动用户真机。

原始证据均在 Git 忽略的 `.screenshots/hds-navigation-20261203/`。`packages/` 归档每阶段主/测试包，避免其它构建覆盖产物；截图、hierarchy、运行时遥测保留独立文件。早期启动/过渡画面和失败尝试不计通过。

| 阶段 | 主包 SHA256 | 用途 |
| --- | --- | --- |
| before | `fb3dc4ded3a94bb85969c20b8be0d898f2b964409e8069af57694a09a4be5f4d` | 改动前默认字号同数据对照 |
| candidate1 | `a7fe6d49…` | HDS 原生主标题不跟随应用字号，失败候选 |
| candidate2 | `2fd9366b…` | 自定义单层主标题槽 + 可变高度 bottomBuilder |
| final | `be49e7737e325a41df2aa77b3c6b710b28b52b1614c008b191f0401d752a414b` | 320/360/600 主体三字号矩阵 |
| final2 | `975fe83f4dd945294d9b90ffcd13b2a5547471f92123605fe9be86b95e252574` | 设置正文顶部占位减 8vp；前三宽设置补验，840 全矩阵；原生209项 |
| final3 | `e6bd1eccf6fd594082cb5dc806899ac2fdec35165aa13de8876e801dd91dc75a` | 材质关闭时显式禁用常规模糊；600 开关/重启及320滚动补验 |
| final4/5 | `6aa5e2e0…` / `06f46903…` | 尝试mask扩展、底栏实色；final5增加负原点阈值及不裁标签内容 |
| final6 | `18a73f82e205ac70c568db40d1c5088c396d41efa971428a2ec6b5e31eca7a03` | 关闭材质时bottomBuilder实色；额外mask造成越界，未作为最终通过包 |
| final7 | `553283d7a4be756c3e7813463b64b1817028962e7f8f4feb9fbd5018bf2960bf` | 最终包：maskExtraHeight恢复0，保留负原点、附加区实色与完整标签 |

final2 测试包为 `4f1a4cb05abcb766797dfab558e3ce802fbec723fbee6bce47f8aa7981d48740`；final7 测试包为 `22cf116c29bcc8c40636bd234206fad527da4fb8bd88e2aa179aea292e103c29`。

## 窗口与字号矩阵

通过现有测试控制器设定应用字号，随后在前台 EntryAbility 内使用 UIContext 回读实际窗口与 vp/px 比例；没有用截图像素或设备型号代替实际窗口宽度。每个宽度的 1/1.3/2 均回读 `maxFontScale=2`、`followsSystemFont=true`。每格检查任务、图库、设置的首屏实际截图及 hierarchy；发现页另存同阶段截图，布局维持原地址栏浮层。

| UIContext 实际窗口 | pxPerVp | 1倍 | 1.3倍 | 2倍 | 阶段 |
| --- | --- | --- | --- | --- | --- |
| 320×720vp | 3 | 通过 | 通过 | 通过 | final 主体 + final2 设置 |
| 360×720vp | 3 | 通过 | 通过 | 通过 | final 主体 + final2 设置 |
| 600×800vp | 2 | 通过 | 通过 | 通过 | final 主体 + final2 设置 |
| 840×900vp | 2 | 通过 | 通过 | 通过 | final2 全部 |

四宽实际字形/标题边界、包阶段和对应文件索引保存为 [verified-matrix.json](../../../.screenshots/hds-navigation-20261203/verified-matrix.json)，每格三个标题共36项。各宽 `verified-title-contact.jpg` 为已实际查看的九宫格，保留完整同名原图。图库的 caption、分段/窄幅 Select 降级、Search、选择操作均可见，主标题、按钮与正文未新出现裁切或重叠。

candidate1 中设置原生主标题在三档字号下 hierarchy 都为 `[36,155][193,246]`，实际深色字形都为149×71px；正文和底栏已放大，不能把配置回读2倍当标题跟随通过。修正后 candidate2 设置实际字形为114×53、148×71、228×108px，对应约1、1.3、2倍，2倍标题框168px高，完整位于56vp主槽内。最终矩阵继续核对了实际字形增长。

### 同数据首屏对照

320 默认字号以同六张 QA 样例对比 `before-same-data-f10-*` 与 final/final2：

- 设置在 final 初版因 MINI 固定56vp使正文下移8vp。final2修正正文占位后，「外观」前后均为 `[42,285][139,351]`，「主题」前后均为 `[180,417][265,477]`，首屏正文位置完全恢复。标题文字在56vp槽中居中，文字边界由 `[36,147][156,231]` 改为 `[36,159][156,243]`。
- 任务标题区64→56vp，内容组上移8vp；图库标题区176→168vp，Search上移4vp、日期上移8vp。没有通过删安全区避让换取空间。
- 320/360/600 的 final2 设置三字号补验完成；840直接使用final2。

## 交互与媒体冒烟

独占新机初始 `realFixture inspect` 均为空记录、无批次、队列稳定。使用已有守卫夹具按独立 `qaRun=hdsnav{宽度}` 追加六张拥有明确 manifest 的透明 PNG、长图、GIF、方向 JPEG、LIVP、HDR HEIC；未创建用户数据副本，未访问用户原件。每阶段 `fixture-inspect-before.log`、`fixture-prepare.log` 保存真实基线和拥有的ID。

- final2 320/2倍：图库「选择→完成」实际点击并退出选择；截图 `final2-f2-gallery-{selecting,selection-done}`。未执行下载、分享或删除。
- final2 320/2倍：任务标题搜索图标实际打开 Search，输入 `long`，稳定前台回读「全部1 / 已完成1」与唯一 `PerfQA-UI-02-long.png`；关闭搜索恢复列表。证据 `final2-f2-tasks-search-{open,filtered-stable,closed-stable}`。
- 同阶段图库 Search 实际输入 `long` 并过滤。新机首次启动“小艺输入法”声明曾抢占前台，后续返回应用确认筛选结果，最后点击系统「取消」退出声明；未同意额外权限。此环境插曲不计应用崩溃，也不计软键盘避让通过。
- final2 320/2倍透明 PNG 实际打开预览，棋盘透明孔、黑色画布、文件名后缀及1/6计数正常。双击后中央蓝点实际像素边界从53×53增到106×106，再双击恢复53×53；恢复适配后左滑到长图，标题与计数变为 `PerfQA-UI-02-long` / 2/6；系统返回回到图库。证据 `final2-f2-viewer{,-zoomed,-fit,-next,-return}`。
- final3 320/2倍任务 List：已结束组由y609滚到y117，切图库再返任务仍为y117，回顶恢复y609。图库 WaterFlow 日期由y825滚至y287。设置 Scroll 同样实际滚动、切页保留位置并回顶。证据 `final3-f2-{tasks,gallery,settings}-*`。未从hierarchy推定精确0–20vp透明度曲线。

最终 **final7** 在320独占模拟器执行原生全量 **209/209**，Failure/Error/Ignore 均0，日志 [final7-native-tests.log](../../../.screenshots/hds-navigation-20261203/320/final7-native-tests.log)。此前final2在360也通过209/209，保留独立阶段日志，不混淆包身份。

本轮没有重新完成GIF暂停/继续与逐帧、LIVP音视频、HDR物理亮度、编辑保存全链路；六张样例的存在不等于这些媒体场景通过。

## 主题与材质

600/2倍下实际选择深色、关闭沉浸光感并滚动。final2 已确认首个Toggle由true→false，但顶部仍模糊，切页返回也未清除；保留 `final2-f2-dark-material-off-{top,rescrolled}` 作为失败证据，不计通过。

final3 显式禁用常规模糊后，600深色关闭状态滚动顶部变为不透明语义底色；强停重启回读开关仍false，再滚动仍为实色；重新打开后模糊恢复。浅色关闭状态滚动也为不透明浅色标题。实际对照见 [material-comparison-contact.jpg](../../../.screenshots/hds-navigation-20261203/600/material-comparison-contact.jpg)，原图 `final3-{dark-off-settings-scrolled,dark-off-restart-scrolled,dark-on-scrolled,light-off-scrolled}`。已恢复「跟随系统」及沉浸光感开启。

后续修正与最终复验：

- 原生 `bindToScrollable` 未自动归一 List/WaterFlow 的负 `contentStartOffset`，早期图库短滚动时清晰日期叠在caption上。final5使用同一几何入口给HDS配置负起点，保持0–20vp相对区间。320探针稳定相对位移为9/14/39vp，返回相对原位0，证据 `final5-gallery-scroll-probe.json` 与同名 probe 图。此前小于识别阈值的手势曾被视为图片点击，以及大幅下拉起点不明的尝试，均保留attempt记录，不计精确曲线通过。没有量化完整透明度/缓动曲线。
- 关闭材质的悬浮Tabs显式实色填充后，在600/2倍稳定复拍中四项文字和图标完整、不透正文。`clip(false)` 保留圆角背景且不裁子内容；首末圆角与中间拼接均检查。稳定截图 `final5-stable-off-gallery-second`。
- 关闭材质时，原生主槽的实色并不会填满bottomBuilder；final6在原附加区Column上按同一bottomBuilder高度填语义背景，不增加节点、材质或额外占位。600任务/图库滚动实图确认caption、分段及Search不再透出清晰正文，重新开启后恢复玻璃效果。
- 早期将maskExtraHeight设为bottomBuilder高度的推断不成立：它额外覆盖了实际TitleBar之外。final6中TitleBar下沿801px，但849px的sticky日期和下方蓝黄图片也被模糊，属于失败阶段。final7恢复maskExtraHeight=0后，严格对齐第一FlowItem原始y：final6为6px、final7为7px，两者TitleBar下沿均801px，sticky「今天」均849..957px。final7标题内红绿/蓝点仍模糊，849px日期与1049px蓝黄角均清晰，越界问题关闭。对照 `320/final6-f2-gallery-medium-scroll` 与 `320/final7-f2-gallery-aligned-scroll`。
- final7在600关闭材质后再滚动图库，整个附加区实色、四项Tabs完整、不透正文；最终图 `600/final7-off-gallery-scrolled`。320最终2倍主标题、caption、分段/Select、Search及选择入口完整，见 `320/final7-f20-gallery`。最后恢复跟随系统与沉浸光感开启。

最终已覆盖的导航首屏、滚动及材质场景中，没有保留已发现但未修复的实际缺陷；不将下面未覆盖项归为通过。

## 边界与清理

本轮主要矩阵是竖屏浅色，深色/材质开关另外在600覆盖。曾请求840模拟器旋转，回读仍840×900vp，没有应用到横屏，故不计横屏通过。分屏、软键盘遮挡、防窥、握姿、减少动态效果、真机材质及横屏完整矩阵尚未验证。

四个实例均已回读字号1、按各自manifest仅移除本轮六张样例，最终inspect均为空记录、无批次、队列稳定，卸载entry_test保留main与数据，并关闭精确自建实例。320/600保留最终final7主包，360/840保留各自最后安装的final2主包；没有停止任何其它会话实例。临时息屏超时恢复命令返回失败，未取得有效超时值回读，随后已关闭本轮实例，不宣称恢复命令本身通过。所有失败的首次冷启动、锁屏/输入法抢前台、定位器断言及过渡帧截图均保留过程记录，不覆盖稳定证据。
