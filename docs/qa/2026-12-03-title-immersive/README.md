> 历史原生 Navigation 候选记录。当前实现与后续验证见 [HdsNavigation 标题栏替换](../2026-12-03-hds-navigation/README.md)。

# HDSTab 页面标题栏沉浸（2026-12-03）

参考 `../TwoFactor/entry/src/main/ets/pages/IndexTitleStyle.ets` 的透明初始背板、0–20vp 滚动渐显与实色降级行为。

当前项目保留原生 Navigation 的可变高度标题区，继续承载任务标题、图库搜索及系统大字号；没有将其替换为 HDS MINI/FULL 固定自定义槽。沉浸背板绘制在真实标题 builder 内，仅背板参与透明度变化，标题与按钮始终保持不透明。任务、图库、设置独立保存进度，发现页原地址栏保持现有布局。批量子页的 HDS 效果改用参考项目的 GRADIENT_BLUR。

List / WaterFlow 的 currentOffset 包含负的 contentStartOffset，回调使用同一个 contentTopInset() 加回顶部占位后再计算进度，确保搜索态、字号变化后的渐显区间仍为 0–20vp。Settings Scroll 使用实际偏移。材质关闭、系统禁用或不支持时渐显语义背景色；防窥显示时背板立即不透明。

## 静态与构建检查

- `npm ci --ignore-scripts && npm test`：391 项通过（host-tests.log）。
- `node --test scripts/test-title-immersive.cjs scripts/test-thumbnail-motion.cjs`：8 项通过，覆盖负原点、不同顶部占位、回顶与动图 Idle 恢复（scroll-tests.log）。
- `./scripts/build.sh assembleHap`：通过，8s237ms（build.log）；保留既有 SDK / 依赖警告。
- `git diff --check`：通过。独立代码复审已关闭偏移原点问题，无剩余高置信问题。
- 原型 `ui.jsx` / `ui-spec.css` 同步标题背板渐显。

## 模拟器与真机

模拟器结果与截图见同目录设备验收报告。真机沉浸光感、材质开关、浅深主题、320/360/600/840vp 及 1/1.3/2 字号完整矩阵未在本次全部复测，不能沿用历史结果作为本次通过证据。

本次保留工作区已有下载、选择等修改；构建与宿主测试针对当前完整工作区，不代表各修改已独立提交验证。
