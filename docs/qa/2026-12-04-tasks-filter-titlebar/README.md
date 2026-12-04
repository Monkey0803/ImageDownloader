# 任务状态筛选移入 HDS 标题栏（2026-12-04）

## 调整

- 任务页五档状态筛选从列表首项移到 HDS 标题栏 `bottomBuilder`，改用图库「图片 / 压缩包」同款
  `AppSegmentButton`（`CapsuleSegmentButtonV2`，`compact` 档全宽等分），滚动时随标题栏常驻。
- 标签去掉动态计数，固定为「全部 / 进行中 / 已完成 / 失败 / 已取消」；数量仍由「已结束 N」等分组标题表达。
- 任务标题行搜索框由 40vp 改为与「全部来源」下拉一致的 32vp 起（`AppSearch.controlHeight`，
  大字号仍按 `settingSelectHeight()` 一起增高）；其它页面搜索框保持 40vp。
- 任务页标题高度、`contentStartOffset`、滚动玻璃起点与常驻提示顶部避让统一加入分段行高度
  （`Space.s8 + tasksFilterHeight`）。

## 实现位置

- `entry/src/main/ets/view/TasksFilterBar.ets`（新增）：状态分段行。
- `entry/src/main/ets/view/shell/ShellRoot.ets`：任务页签渲染 `TasksFilterBar` 到 `bottomBuilder`。
- `entry/src/main/ets/view/TasksTitleBar.ets`、`view/AppSearch.ets`：搜索框与来源下拉同高。
- `entry/src/main/ets/view/screens/TasksScreen.ets`：删除旧横向筛选行，摘要块按条件渲染。
- `entry/src/main/ets/viewmodel/TasksViewModel.ets`：删除 `statusLabels` 与计数拼装，保留 `statusCounts`。
- `entry/src/main/ets/theme/Metrics.ets`、`util/ShellGeometry.ets`：任务标题/列表原点/提示避让几何。
- `designs/image-downloader-ui/screen-tasks.jsx`、`ui-spec.css`：原型同步为标题栏内分段行。

## 验证

- `devecocli check arkts`（本次改动的 10 个 .ets 文件）：0 error；仅既有权限 / 异常处理警告。
- `devecocli build`：BUILD SUCCESSFUL。
- `devecocli build --modules entry@ohosTest --product default`：BUILD SUCCESSFUL。
- `npm test`：414/414 通过，无失败、跳过。
- 模拟器 `127.0.0.1:5555` 设备单测：`Tests run: 224, Failure: 0, Error: 0, Pass: 224`
  （含更新后的 `ShellGeometry` 与 `TasksViewModel` 用例）。
- 模拟器深色、默认字号、任务页：
  - [默认](tasks-default.jpeg)：搜索框与「全部来源」实测同一高度（layout dump 均为 `[153,249]`，96px ≈ 32vp）；
    五行分段完整等分显示，无截断。
  - [滚动后](tasks-scrolled.jpeg)：分段行固定在标题栏，与搜索行共享滚动玻璃。
  - 点「失败」显示「此状态下没有任务」，点回「全部」恢复正常；切到图库再回任务后重新点「失败」仍生效。
  - 来源下拉可展开；搜索输入 `ty` 后点清除按钮恢复空输入，且没有误触状态分段。

## 未验证 / 边界

- 浅色主题、320vp、1.3 / 2 倍字号、横屏与分屏未逐项截图复验。2 倍字号下分段放不下时按
  `AppSegmentButton` 既有逻辑降级为下拉，属于规范允许的降级。
- 真机 `hdsMaterial` 点光/折射与关闭沉浸光感的实色回退未复验；模拟器只验证 COMMON_BLUR + 语义玻璃色。
- 下载进行中 / 暂停 / 完成导致状态刷新后的标题栏点击未在本轮触发（已用切换页签触发 sync 后复点验证）；
  真机专项回归仍建议补做。
- 防窥、应用锁、常驻提示与返回顶部在任务页的叠加位置未专项截图。
