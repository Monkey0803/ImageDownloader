# 任务页来源筛选移入标题行（2026-12-04）

- 调整：把「全部来源」下拉从标题下方独立一行移到搜索框右侧，与搜索框、更多操作按钮同一行。
- 宽度：新增 `ui_control_taskSourceWidth = 136vp` 令牌，`SettingSelect` 新增 `selectWidth` 参数；来源名长短不改变控件宽度，超出部分截断。
- 几何：任务标题行恢复为 HDS 主标题槽 56vp；来源筛选行删除后，列表 `contentStartOffset`、滚动阈值、返回顶部与常驻提示的顶部避让统一按 `topInsetForTasks(..., false)` 计算，不再预留来源行高度。

## 实现位置

- `entry/src/main/ets/view/TasksTitleBar.ets`：来源下拉并入搜索行；删除独立 `TasksSourceFilter`。
- `entry/src/main/ets/view/Widgets.ets`：`SettingSelect` 增加 `selectWidth`，固定收起宽度。
- `entry/src/main/resources/base/element/float.json` + 生成的 `theme/UiValues.ets`：新增来源控件宽度令牌。
- `entry/src/main/ets/pages/Index.ets`、`view/screens/TasksScreen.ets`：任务标题行高度与列表顶部占位改为单行高度。

## 验证

- `npm test`：413/413 通过。
- `./scripts/build.sh assembleHap`：通过。
- `./scripts/build.sh assembleHap -p module=entry@ohosTest -p product=default`：通过。
- 模拟器（深色、默认字号）：
  - [默认来源](default.jpeg)：搜索框 + 全部来源 + 更多操作同一行，宽度固定。
  - [长来源名](long-source.jpeg)：切换到长名称来源后控件宽度不变，文字截断。
  - [滚动](scrolled.jpeg)：滚动后标题行仍保持单行，并出现滚动玻璃模糊。
- 浅色主题、320vp、1.3 / 2 倍字号、真机与来源菜单长列表未逐项复验。

## 边界

固定宽度按默认字号选择 136vp；2 倍字号下「全部来源」可能截断，若需要完整展示需另定大字号策略。
