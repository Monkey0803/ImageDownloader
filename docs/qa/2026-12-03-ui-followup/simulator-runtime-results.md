# 5555 模拟器运行时验收进展

证据根目录：`.screenshots/ui-followup-20261203/simulator/`。每个截图保留完整 hierarchy JSON、文字/点击边界摘要。`runtime-matrix.json` 汇总运行时 API 回执。

## 尺寸与字号

运行时 `UIContext.vp2px(1)=2.4761905670166016`，主窗实际 **387.6922934718391 × 775.3845869436782 vp**。`fontScale=1/1.3/2` 分别通过 Configuration 回读确认，`maxFontScale=2`、`followsSystemFont=true`。这次可以记录精确应用字号比例，不能用此前系统离散滑条档位替代。

| 请求宽度 | 实际宽度 | 结果 |
| --- | --- | --- |
| 320vp | 387.692293vp | recover CheckRecoverPreConditions failed |
| 360vp | 387.692293vp | 同上 |
| 600vp | 387.692293vp | 同上 |
| 840vp | 387.692293vp | 同上 |

四种宽度均被主窗兼容模式拒绝，未算通过。原状态已记录在 `original-state.json`；临时字号通过 `ui-restore` 恢复 1，窗口没有成功改变。

## 当前真实问题（已反馈主代理）

- 旧标题实现精确2倍时，图库metadata底281px，分段按钮顶221px，重叠60px；`04-font2-gallery`。
- 主包8s407ms的新标题实现解除了图库metadata/分段重叠，但四页顶部出现约168px额外空白，图库日期分组和首图被长高后的搜索材质遮挡；已向下回顶复验仍存在，见`08-new-font2-gallery-top`。
- 同包2倍字号任务subtitle y415..485 与筛选按钮top425仍重叠60px，`08-new-font2-tasks`。
- 同包2倍字号设置分组“显示效果 HarmonyOS 高级设置”横向溢出，右侧操作名称裁切，`08-new-font2-settings`。
- 精确1/1.3/2的四页证据分别见`11-new-font1-*`、`09-new-font13-*`、`08-new-font2-*`。

## 预览与编辑

opt-in `qaProfile=ui` 在原ID集合为空的状态下新增6个manifest拥有的样例。编辑副本单独保留。

- 透明图预览正常，执行有效pinch后放大，点击适合屏幕恢复后横滑成功切至长图2/3；`05-viewer2-pinch`、`05-viewer2-next-fit`。
- 长图展示顶部/底部/进度/适合宽度控件。
- 对ui-1透明PNG选择1:1后保存副本成功，新增`origin=edited`、ID `1796273719296_1`，落盘 `edits/edit-1796273719296_1.png`；拉取`06-edited-copy.png`检查为300×300 RGBA，原300×400文件未覆盖。`06-post-edit-state.json`保留登记证据。
- GIF两次截图可能同相位；a/c图片区域有像素差异，不能凭a/b相同判静止。暂停入口可操作，未据此宣称所有媒体格式通过。
- 新包2倍字号“保存当前帧”完整换两行可达，`10-new-gif2`；编辑画布透明孔已显示棋盘，`10-new-editor2`（旧`06-editor2`为黑底）。
- ui-5加载为MovingPhoto节点，`10-new-live2`，尚未完成实况音视频播放验收；HDR表现尚未验收。

## 其他模拟器只读盘点

5557与10031均为phone/emulator，1320×2232px，DisplayManager虚拟440×744、density3。5557当前锁屏（Focus16=SCBScreenLock），10031桌面（Focus11=SCBDesktop）。仅只读盘点，没有安装、设置变更或触摸操作；完整记录`inventory-5557.txt`与`inventory-10031.txt`。

## 通道说明

`hdc -b` debug根目录需相对`data/storage/el2/base/cache`。为避免反复挂起，命令通过绝对debug挂载路径 `/mnt/debug/100/debug_hap/com.example.imagedownloader/data/storage/el2/base/cache/` 的`file send`写入，并读取回执。直接写入可能遇到空文件读取竞态，空回执不计有效测试。`smode`被系统拒绝，未切换root daemon。

## 标题修复第二次复验（8s782ms主包）

- 四页额外顶部空白减少，图库日期分组已回到搜索框下方。
- 但图库主标题与选择按钮被父级clip遮住：hierarchy仍报告标题y78..197，截图该区域没有标题；见`13-tablet-font2-gallery`。已反馈主代理修复，未算通过。
- 设置分组“高级设置”在2倍字号下改为下一行，完整bounds[1003,948][1299,1067]，原横向裁字已解。
- 只覆盖主包后运行时仍是387.692293vp兼容窗，recover320仍拒绝，等待同为tablet的测试模块覆盖并原生冷启动后重新判断。

## HDR/错误态补验

`14-hdr2`：ui-6 HEIC在本模拟器显示解码失败，未记HDR视觉验收通过。错误态可见“预览不可用/图片无法解码或文件已失效”和重试；背景为浅灰而非黑画布，错误浮层与底层占位文字叠放，已反馈主代理。尚待确认样例有效性及模拟器HEIC能力。

## 原生 tablet 与标题浮层复验（6s161ms主包）

- main/test均声明phone+tablet并覆盖安装、冷启后，主窗口原生运行：`latest-inspect2-result.json`回读1440×960vp、pxPerVp=2、status=1。
- 精确2倍字号下，图库主标题、metadata、选择按钮完整显示；分段、搜索框、今天日期与首图顺序正常，没有此前裁切/叠放，`17-latest-gallery2.jpeg/json`。发现地址栏已回顶部，导航与内容分离，`17-latest-font2`。
- 顶端系统菜单通过hierarchy定位“切换悬浮窗”，切换成功；`floating-inspect-result.json`回读504×896vp、pxPerVp=2、status=4。系统视觉缩放与截图物理宽度不用于推算vp。
- 该状态下尝试320vp，控制器先recover仍被CheckRecoverPreConditions拒绝，因此未执行resize，实际仍504vp。`matrix-w320-f2-configure-result.json`和同名前缀四页只表示这次被拒绝的尝试，**不能算320vp通过**。
- 当前504vp/2倍字号的任务标题/副标题/筛选已无重叠，设置“高级设置”换行完整；宽度矩阵等待控制器在FLOATING时跳过recover后复验。

## 原生悬浮窗媒体补验

`19-latest-heic2`（504vp/2倍字号）：HEIC仍解码失败，错误态已改成黑画布和单一说明/重试，重复占位消失。但预览头部文件名、详情、关闭与系统悬浮窗口标题控制叠放；hierarchy文件名实际可见bounds仅15px高、两个操作按钮23px高，已反馈主代理处理caption避让。未宣称HDR成功。

## Caption 修复与实际504vp字号覆盖（12s486ms主包）

- `23-caption-viewer2`：2倍字号透明图预览头部已在系统caption下完整显示，详情按钮实际点击打开`23-caption-viewer-detail2`；关闭详情后点击应用关闭按钮回root，`23-viewer-closed`。
- `23-caption-editor2`/`23-caption-editor-crop2`：编辑标题、返回、保存按钮均位于caption下完整显示，透明区棋盘可见。选择1:1后点击保存副本成功退出编辑；新增第二个独立QA编辑副本`1796274651708_1`，与首个副本一起保留供审阅，登记在`23-post-caption-edit-state.json`。
- `actual504-f1-*`、`actual504-f13-*`、`actual504-f2-*`各保存四页与hierarchy；每组configure回执确认为504×896vp、fontScale=1/1.3/2，不冒充320/360/600/840验收。
- FLOATING跳过recover后的320和840请求均无API错误，但实际仍504×896vp，延迟再inspect也未变；见`grid-w320-f2-configure`、`grid-840-test`、`grid-840-reinspect`。SDK对非freeform主窗的resizeAsync无效这一限制由主代理确认，未用setWindowLimits或系统参数绕过。
- GUI探索`设置→系统→智慧多窗`：仅智慧多窗应用栏、兼容模式、悬浮窗样式、内滑启动悬浮窗、自动画中画。样式弹窗只有便捷/标准/沉浸，原值便捷，取消未修改；兼容页“暂无应用”。无自由多窗开关。证据`24-smart-multiwindow-stable`、`24-floating-style-stable`、`24-compatibility-stable`。
- 系统字号仍标准（slider index2）、粗细1、显示缩放1，`24-settings-after-tutorial`。仅应用字号临时改变。
- 一次ui-restore返回窗口模式未恢复并保留快照，随后冷启实际已回原1440×960vp/status1/font1，`caption-inspect-result.json`；控制器后续需支持模式已匹配时直接完成恢复，保留快照直至验证。

## 最后状态与设备单测

- 4s786ms测试模块成功恢复原1440×960vp/status1/font1，且确认`ui-window-original.json`只在成功后被删除。
- `native1440-f1-*`、`native1440-f13-*`、`native1440-f2-*`补充原生1440vp窗口三种精确字号各四页；回执可核对实际1440×960vp及fontScale。
- 209例最终设备单测全部通过：Tests run209，Failure0，Error0，Pass209，Ignore0。完整日志`device-tests-final.log`，测试包mtime2026-12-03 13:12:15，SHA256 `b716a69f546c1ad05da56e64686fd8508ed9944b3ac1a28aeb6b2a45b1e0c5dd`。
- 单测后按AGENT.md仅卸载entry_test模块并保留数据，force-stop后启动主应用。`27-post-tests-main`/`27-post-tests-settings`保存最终默认字号和跟随系统主题证据。系统字号、粗细、显示缩放未更改；应用最终恢复1倍，原生全屏。
- 当前主包mtime2026-12-03 13:09:04（12s486ms），SHA256 `c76b2e0c1a4f586a84e7e4245b7315b8f7326c5a4759af3d50342f000e779708`。
- 按主代理要求，暂时保留manifest-owned QA6样例与2个编辑副本，等待干净专用模拟器的目标宽度矩阵方案决定后再清理样例。没有删除用户图片，没有操作5557/10031设置或应用数据。

## 5555 最终样例清理

2026-12-03完成：`cleanup-final/inspect-before-unlocked.log`确认6个manifest拥有样例加2个编辑副本；`cleanup-final/cleanup.log`通过1/1；`cleanup-final/inspect-after.log`仅保留`1796274651708_1`和`1796273719296_1`。仅移除该run拥有的6个样例，未删除用户原图，未覆盖原数据。清理后仅卸entry_test模块保留数据，force-stop后恢复主应用，默认字号/跟随系统主题不变，`cleanup-final-gallery-preserved-copies`显示图库2张。首次清理检查因模拟器自动锁屏被TestAbility onDestroy中止，解锁后重新检查并成功，不计有效验收失败。
