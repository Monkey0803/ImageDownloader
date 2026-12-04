# 任务页标题栏 HDS 沉浸光感（2026-12-04）

## 调整

- 任务页标题控件从 `ShellRoot` 的绝对定位浮层迁回 HDS `RootMainTitle` 的 `stackBuilder`，与图库共用同一套
  标题栏材质、滚动玻璃与安全区几何。搜索框和来源筛选因此进入组件级沉浸材质的有效区域。
- 删除任务标题浮层与 `shellTitleFallbackBlur` 兜底模糊；材质关闭 / 无材质 / 设备不支持时统一由
  `shellTitleStyle` 回退语义实色。
- `SettingSelect` 新增仅标题栏实例使用的 `useImmersiveMaterial`：材质生效时透明背景 + 系统材质 + 系统字色，
  其他设置页 / 筛选面板调用保持原不透明外观。
- `TasksViewModel` 新增 `showSources` / `hasRecords` / `selectedCollectionName` 稳定字段，并记忆化来源选项数组，
  避免任务状态刷新时 HDS 标题槽反复重建；这是对历史「标题控件丢失触摸命中」的防回归处理。

## 实现位置

- `entry/src/main/ets/view/shell/ShellRoot.ets`：移除任务标题浮层；`rootMainContent` 传入 `tasks`。
- `entry/src/main/ets/view/shell/RootTitles.ets`：`RootMainTitle` 任务分支渲染 `TasksTitleBar`。
- `entry/src/main/ets/view/TasksTitleBar.ets`：读取稳定字段；来源下拉启用沉浸材质。
- `entry/src/main/ets/viewmodel/TasksViewModel.ets`：稳定 `showSources` / `hasRecords`，来源选项记忆化。
- `entry/src/main/ets/view/Widgets.ets`：`SettingSelect.useImmersiveMaterial`。
- `entry/src/main/ets/view/shell/ShellStyle.ets`：删除 `shellTitleFallbackBlur`。
- `scripts/test-title-immersive.cjs`、`entry/src/ohosTest/ets/test/TasksViewModel.test.ets`：测试同步更新。

## 验证

- `devecocli check arkts`（本次修改的 7 个文件）：0 error；仅有既有权限 / 异常处理警告。
- `npm test`：414/414 通过，无失败、跳过。
- `devecocli build`：BUILD SUCCESSFUL。
- `devecocli build --modules entry@ohosTest --product default`：BUILD SUCCESSFUL。
- 真机 Mate 70 Pro：安装成功，`EntryAbility` 启动成功，Smoke PASS。

## 未验证 / 边界

本轮未执行自动化 UI 走查（按工具规则，UI 验证需用户显式发起）。以下项目需要在模拟器 / 真机上补做并留截图：

1. 图库与任务在同一主题、同字号下滚动，对照标题区整条玻璃背板及搜索 / 来源胶囊的材质表现。
2. 历史命中回归：任务页搜索 `ty` → 清除 → 再次搜索 → 打开来源下拉 → 选择来源 → 清除搜索。
3. 任务状态刷新后（开始下载 / 暂停 / 完成）再点清除与来源下拉，确认不穿透到状态筛选。
4. 关闭沉浸光感 / 选择「无材质效果」/ 防窥：标题与控件回退实色且仍可操作。
5. 320 / 360 / 600 / 840vp、横屏 / 分屏、浅深主题、1.3 / 2 倍字号。
6. 真机 `hdsMaterial` 点光与折射；模拟器通常只验证 COMMON_BLUR + 语义玻璃色，不能替代真机结论。

来源下拉固定 136vp 的历史边界不变：2 倍字号下长来源名可能截断，本次不改变该策略。
