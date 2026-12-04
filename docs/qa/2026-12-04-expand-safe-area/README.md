# expandSafeArea 组件沉浸式调整（2026-12-04）

## 依据与最终实现

参考用户提供的 [全屏沉浸式 XML 规范](</Users/huxiaohui/Documents/Quiet.md/鸿蒙/HarmonyOS 全屏沉浸式实现规范（expandSafeArea 组件方案）.xml>)，采用“背景延伸、内容避让”。Index、Viewer、ImageEditor 的根容器已有百分比尺寸、对应背景和显式 `expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])`，继续复用；不向滚动项、弹层或 Video 复制扩展属性，也不扩展 KEYBOARD。

- 移除 EntryAbility 的 `setWindowLayoutFullScreen(true)`。三个页面由组件扩展背景，窗口不再被全局改为全屏布局。
- 普通窗口本身已提供标题的布局避让，HDS 根标题及批量子页均设置 `avoidLayoutSafeArea=false`，防止重复加 safeTop；保留各自的 `enableComponentSafeArea` 与正文几何职责。
- 编辑器以内部 Column 的实际高度及窗口坐标计算画布。顶部和底部只补布局尚未避让的部分；折痕先从窗口坐标转成 Column 坐标。工具区保留180vp上限，并按实际剩余区域收缩、内部滚动；不缩小文字。
- 避让和折叠监听在 `loadContent` 成功、UIContext 可用后统一挂载。窗口阶段代次拦截销毁后迟到的加载回调，监听仍由既有销毁流程释放。

XML 中36vp/24vp是示例估计值，本项目继续使用 SafeAreaController 的当前窗口 UIContext 换算与实时测量。SystemBars 的主题前景色、预览显隐及最后 owner 退出后的恢复属于文档列出的特殊窗口能力，继续由原服务串行管理；背景扩展不再切换全局窗口布局。悬浮下载小窗不按全屏页面处理。未改权限、存储格式或业务导航。

## 验证

| 检查 | 结果 |
| --- | --- |
| `npm test` | 407/407，通过，无失败或跳过 |
| 最终候选7模拟器原生全量 | 209/209，通过，0失败/0错误 |
| 主包 `assembleHap` | 通过，8s307ms |
| 测试包 `assembleHap ... entry@ohosTest` | 通过，7s504ms |
| 独立生产代码、测试复审 | 通过，无剩余高置信 P1/P2 |
| `git diff --check` | 通过 |

保留既有 SDK / 依赖构建警告，不表示零警告。完整日志在本目录。

设备阶段、包身份、12格根页矩阵、6格编辑器矩阵及最终包小范围补验见 [设备记录](device-results.md)。窗口尺寸通过 UIContext 回读，不由截图像素推定；标题实际字形也随1/1.3/2倍增长。320/600两宽默认与2倍下四根页共16组同数据对照，标题、Search、正文及底栏关键边界与原包完全一致。背景在状态栏、页面及手势区连续，无浅深主题色缝。

测试专用 UiWindowControl 新增只读 `layoutFullScreen`：原包为true，组件候选及最终包为false。它不进入主包；带字号的 owned-fixture `ui-open` 仅供测试进程重启后仍能准确测量媒体页，复用原始快照恢复，兼容省略字号的旧JSON命令。

### 验证中发现并关闭的问题

- 仅删除全局全屏会让根HDS标题重复增加39vp，Search压到正文；取消重复标题避让后恢复原边界。批量子页同类问题也通过同字号对照确认并修复。
- 编辑器背景根栈虽绘制到720vp，内部Column实际只有653vp。原代码按整窗计算使工具区超出安全布局67vp，并触发系统手势。改实际视口后，默认及放大字号真实点击1:1、重置、放弃与返回均通过，工具区止于系统导航区上方。
- 预加载阶段读取尚无UIContext的窗口会留下两条初始化失败日志；最终包改为加载成功后挂载，冷启动同tag及当前PID查询不再出现该失败，稳定避让仍为39/28vp。
- 短窗口/悬停态头部高于上分区时，工具上限改按实际固定前缀扣除，宿主回归覆盖画布归零与折痕坐标转换；物理折叠硬件未在本轮验收。

早期失败候选、定位器断言及冷启路由竞争保留为过程证据，不计通过。测试字形/截图与最终包检查的具体阶段均在设备记录中区分。

## 包与边界

最终主包 SHA256：`4d75853ae1f0ac810b7d5c1af4e62a42a240d16f140d2a3fdaa64365ff8af64e`。

最终测试包 SHA256：`d1f0cb0d956953265e2c8c0d293e0c71b593d8bd5b85cf1ad1f2f832955758d1`。

归档包、截图、hierarchy与遥测在 Git 忽略目录 `.screenshots/expand-safe-area-20261204/`。工作保留共享工作区既有HDS标题、下载投递等修改；构建针对完整工作区，不能作为其它修改的独立提交验证。真机、横分屏、真实折叠/握姿/防窥及完整媒体链路的未测范围以设备记录为准。
