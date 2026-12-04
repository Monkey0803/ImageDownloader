# 任务标题栏交互回归

- 用户反馈：[无匹配结果时标题控件无法操作](before.png)。模拟器复现：搜索后，清除按钮与来源下拉均不响应；仅调整空态触摸和滚动绑定未解决。
- 修复：HDS 标题仍负责背景与滚动占位；任务搜索、菜单和来源选择控件放在同一标题位置的上层，避免 HDS 标题构建槽在任务状态刷新后失去触摸命中。列表顶部占位沿用原有 `ScreenMetrics.tasksHeaderHeight()`。
- 模拟器验证：输入 `ty` 后显示[空结果](empty.jpeg)；点击清除按钮[恢复列表](cleared.jpeg)；再次输入 `ty`，点击来源打开[菜单](source-menu.jpeg)，选择来源并清除搜索后[显示对应任务](source-cleared.jpeg)。深色主题，默认字号。
- `./scripts/build.sh assembleHap`、`git diff --check`、响应式宿主测试通过。浅色主题、横屏、分屏、放大字号和真机尚未验证。
