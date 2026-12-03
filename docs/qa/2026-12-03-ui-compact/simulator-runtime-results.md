# 紧凑化模拟器 GUI 验证

## 基线

使用独立 Compact320/840_20261203 实例，端口 10071/10074；未操作 5555、5557、10061 或其它会话 VM。DeviceInteraction 工具不可用，复用 HDC hierarchy、截图与 opt-in PreviewGestureRunner。

320 基线已完成：before 归档 main SHA256 `83f16815abafc77837cf7bef88b219c4fba21407291e3391e27af9c94a59d076`、test `e16774c1f3f204a3331bc1adb09d71d17725fb123dc0bf8d45bcafed78264432`。UIContext 实测 320×720vp，pxPerVp=3，fontScale=1。四 root 证据 `.screenshots/ui-compact-20261203/simulator/320/before-confirmed-f1-{discover,tasks,gallery,settings}.{jpeg,json}`。

首次 inspect 原 ID 为空、batches=0、settled=true；prepare 仅追加 run `compact320-1203` manifest 拥有的 6 张样例，保持至 after 同数据对照。首轮无前台能力产生的 GetCurrentTopAbility 失败不计有效结果；由测试 runner 内部 startAbility 后测量成功。

## 第一版 after：360vp 与媒体交互

360×720vp@3 的三字号四页、透明 PNG 预览及编辑均完成，证据 `360/after-{f1,f13,f2}-*`。图库保留既有两列规则，2x 分段仍有足够宽度显示两项，字号真实增长，关键操作没有裁切。

`360/after-media-*` 补验 2x 长图双指放大，MID-BRAVO 字形明显增大；点“查看全图”复位后左滑到 GIF，3/6 页码回读正确，两帧时间码从 0.000 到 0.400，证明动图实际播放；继续左滑查看 EXIF JPG 和 LIVP 画面。HEIC 在本模拟器走无法解码错误态，重试可点但仍解码失败，不能据此认定 HDR 支持通过。长图在放大状态首先左右平移图像，复位后才滑图，此为预期交互。

360 此阶段 ui-restore 回读 fontScale=1，停止服务，cleanup 只清 owned6，inspect 回读空记录，实例停止。首次冷启 30 秒息屏导致空层级/锁屏启动失败，已唤醒解锁；曾临时调用 `power-shell timeout -o 600000`。早期 `timeout -r` 打印失败，后续 after-02 已通过 `hidumper ... -f` 配合 timeout restore 正确恢复；最终实测 Timeout=30000ms 且无 OverrideTimeout，证据 `360/final-power-restored.txt`。

## 第一版 after：600vp

600×800vp@2 三字号四页、透明 PNG 预览及编辑已完成。2x 图库分段切到压缩包再恢复图片，字形高度 28→37→56px（1/1.3/2）；筛选 AppSheet 在 2x 下居中、可内部滚至末端并返回关闭，证据 `600/after-f2-{segment-*,filter*}`。截图暂露部分滚动内容后，下滑/上滑能完整访问，不将可滚动内容的暂时裁边记为不可达。

600 restore 回读字号 1，停止服务、只清 manifest-owned 六样例、inspect 回读空记录，并仅卸载 entry_test 保留主模块。PowerManager 在 timeout restore 命令后回读原 Timeout=30000ms 且无 OverrideTimeout（`600/power-restored.txt`），命令自身打印 failed 与实测状态不一致，以实际回读为准。实例已停止。

## 第一版 after：840vp 与矩阵汇总

840×900vp@2 三字号四 root、透明 PNG 预览和编辑完成，保留同六个 owned 样例的 before/after 对照；contact-840 已复核，无新布局故障。restore 回读字号 1，停止服务、只清 owned6、inspect 为空、卸 entry_test 保留 main，PowerManager 回读 Timeout=30000ms 无 override，实例停止。

[十二格矩阵表](window-font-matrix.md) 与 [逐格实际几何 JSON](../../../.screenshots/ui-compact-20261203/simulator/window-font-matrix.json) 均已生成。全十二格的候选阶段布局通过。该阶段主包为 776f，后续 after-02 改动的预览纵排、危险色与主题栏另行补验，旧截图不冒充最终包。

## 最终 after-02 补验

after-02 main `10c2378dbf07963de4cd74cd275c1ee335251c592f5a1d27f823c8b040db15b2`、test `7ef43f97893d246b4d839c11334dab7922fea30f76580050f5a59bba76bc8d74` 已在独立 360vp 实例安装。

- `360/final-f1-viewer*` 与 `final-f2-viewer*`：五个默认纵排操作按钮均为 72×52vp；2x 下三项自然增高到 97vp、两项为 65vp，关键名称完整换行，详情与关闭均实际点击验证。
- 2x owned 透明 PNG 实际执行画笔红线、矩形、撤销矩形、旋转 90 度及另存副本，证据 `360/final-editor-{brush-drawn,rectangle-drawn,undone,rotated,save-result}`。矩形消失而画笔保留，旋转后四角颜色与笔迹同时旋转。独立成品 `1796289350813_1` 从真实图库打开并回读详情 400×300（`final-copy-{gallery,viewer,detail}`）。原六个样例 SHA 前后完全一致（`final-fixture-{before,after}-edit-sha256.txt`）。
- 默认字号末项永久删除确认呈危险红字，取消实际点击成功，没有执行删除：`final-danger-{confirm,cancelled}`。系统栏退出 Viewer 后默认浅色黑字保持可读；深色与系统栏真机补验见 real-runtime-results.md。
- ui-restore 回读字号 1，测试服务已 stop。

## 840 基线与环境记录

840 基线四 root 完成，实测 840×900vp、pxPerVp=2、fontScale=1；同目录 `before-confirmed-f1-*`。owned6 的 manifest 与空记录 baseline-state 已归档。额外采集透明 PNG 预览和编辑基线 `before-f1-{viewer,editor}`，关闭/返回均实际点击后回读。

840 首次冷启尚未建立用户时安装返回 user not exist，随后正常；首次启动锁屏已按 hierarchy 解锁。bootstrap 在慢截图后完成准备，后续冗余 prepare 被原 run 守卫拒绝，没有重复追加或覆盖；准备后的 manifest 与 inspect 均仅六个 owned ID，最终已按该 manifest 清理。保留这些环境/准备记录，不将其记为应用 UI 缺陷。

320 额外预览证据为 `before-ready-f1-viewer*`，三张样例列表的页码、详情打开、系统返回及关闭均实际操作；编辑 `before-f1-editor*` 仅打开与返回，未保存。`before-button-geometry.json` 将 hierarchy 像素按钮边界除以各自 UIContext 的 pxPerVp，保留改造前真实几何。

## 第一版 after：320vp

不可变归档 `.screenshots/ui-compact-20261203/packages/after/`：main `776f92f9498295e577347f545564a9a3602f145082b5bdc5070eefd851bb5101`，test `fd113f945df18974d6265c18b49744195ab75c67c1a8a401143189a2e316f091`。

- 320×720vp 的 1/1.3/2 字号四 root、透明 PNG 预览与编辑布局完成；证据 `after-f1-*`、`after-f13-*`、`after-f2-*`，2x 归顶四页补证为 `after-f2-top-*`。字号变更会保留滚动位置，原 `after-f2-tasks` 的筛选滚到标题下，实际下滑归顶后正常，不判为布局故障。
- 默认真实尺寸：发现普通图标按钮 40×40vp、原指定书签 36×36；普通 Pill 高 40、小 Pill 高 32；任务卡片图标 38×38；图库分段选项高 28、外框 32；编辑工具 46×44，未强制 48vp 外层。图库图片字形高度从 42px 增到 55px（1→1.3）；2x 窄幅切为 Select。
- 同数据同窗口默认字号对照：发现 Web 内容从 `[48,561][912,1632]` 变为 `[36,477][924,1704]`，UIContext 比例 3 下内容高度由 357vp 增至 409vp（增加 52vp）；图库 Search 从 y621..765 变为 y525..669，输入框仍 48vp，工具区收紧 32vp；手机页边距由 16vp 变 12vp。
- 导航默认/1.3 高 56vp，2x 高 64vp，运行时切换后边界动态刷新。2x 设置及任务均滚到稳定末端，末项位于导航上方；设置末项打开删除确认并取消，未执行删除。证据 `after-f2-settings-bottom-10`、`after-f2-tasks-bottom-4`、`after-f2-bottom-delete-{confirm,cancelled}`。
- 发现系统删除确认的危险操作为蓝色，已报告主代理安排颜色修复；不将该候选的危险色记为通过。原生确认在 2x 下内容与两项操作均可见且取消可点击。
- 2x 实况三张列表的图标、1/3 页码、详情与关闭可用：`after-live-f2-viewer*`。这不证明实况音视频、HDR 或真实材质的真机效果。
- 2x 透明 PNG 裁剪 1:1 保存独立 copy `1796288180321_1`，state 和真实图库详情均回读 300×300；原六个样例文件 SHA 前后完全一致。证据 `after-edit-save-*`、`fixture-{before,after}-edit-sha256.txt`、`after320-copy-viewer-gui`、`after320-copy-detail`。测试 runner 拒绝直接打开非 owned copy 的结果不计有效预览，后续使用真实图库点击补验。
- 本阶段 native 209/209 通过，Failure/Error/Ignore 均 0：`320/device-tests-after.log`。ui-restore 回读 fontScale=1 后停止服务，cleanup 只移除 manifest-owned 六张样例；inspect 仅余编辑 copy，保留文件与记录。320 实例已停止。

## 最终原生测试

最终 after-02 native 209/209 通过，Failure/Error/Ignore 均 0，完整日志 `360/device-tests-final-after02.log`。候选 776f 阶段也在 320 通过 209/209，阶段日志独立保留，不混用包身份。

## 最终清理与验证边界

360 after-02 的成品稳定预览见 `final-copy-viewer-stable.jpeg`，保留红线与旋转结果；危险确认红字且取消成功，最终 native 209/209 均通过。ui-restore 字号 1、原主题与 galleryAutoplay 已恢复，服务已 stop；仅清 owned6，inspect 只余编辑 copy `1796289350813_1`，entry_test 已卸且 bundle 仅 entry。PowerManager 回读 Timeout=30000ms、无 OverrideTimeout，实例已停止。

320 最后冷启只卸 entry_test（`-k` 保留数据），bundle 回读只含 entry，见 `320/final-{uninstall-test-module.log,bundle.json}`；其 copy `1796288180321_1` 已在 cleanup 后 inspect 与真实图库预览/详情确认。360 最终 copy `1796289350813_1` 同样保留；600/840 cleanup 后 inspect 均空。四个本轮 Compact VM 最终均已停止，未关闭用户或其它会话 VM。

本轮矩阵为竖屏浅色的四宽三字号布局与关键交互，未扩大为横屏、分屏、主题、材质、键盘与异常业务的全组合通过。HEIC 模拟器解码失败单独记录；HDR、真实材质、防窥、握姿和实况音视频以真机证据边界认定。系统栏真机结果见 [真机报告](real-runtime-results.md)。
