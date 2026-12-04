# 任务页标题栏调整

- 调整：移除“任务”标题及运行摘要；搜索框常驻主标题槽；来源筛选移入 HDS 标题栏 `bottomBuilder`；任务列表顶部占位与标题高度统一计算。
- 对照：[调整前](before.png) · [模拟器调整后](after.jpeg) · [来源菜单](source-menu.jpeg)。调整前来自用户提供的截图，调整后为本机模拟器同一任务数据（12 条已结束任务）；显示尺寸和状态栏时间不完全相同，不能据此量化密度变化。
- 静态验证：`git diff --check` 通过；`./scripts/build.sh assembleHap` 通过；`node scripts/test-responsive-layout.cjs` 9/9 通过；`node scripts/test-mvvm.cjs` 14/14 通过。
- 模拟器验证：深色主题下任务页展示常驻搜索和来源筛选；来源菜单可展开并选择，选中后显示对应来源统计及 9 条已结束任务；输入框可输入。浅色主题、横屏、分屏、1.3/2 倍字号、真机及材质开关尚未逐项验证。
- `bash scripts/check-guards.sh` 因已有 `docs/qa/2026-12-03-hds-navigation/device-results.md` 中记录的私网地址失败；本次未改动该文件。
