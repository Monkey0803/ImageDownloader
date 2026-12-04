# HDS 标题栏滚动玻璃（2026-12-04）

- 调整：标题栏样式与「设置」tab 共用同一套 `titleStyle`。静止时标题栏透明；列表 / 图库 / 任务滚动后，HDS `scrollEffectStyle` 才铺 `title_glass` 背板并启用原生模糊。设备支持 `hdsMaterial` 时使用 `IMMERSIVE_GRADIENT_BLUR` 与系统材质，不支持时退回 `COMMON_BLUR` + 语义玻璃色。
- 任务页的搜索 / 菜单 / 来源筛选仍放在与 HDS 标题同位置的浮层：直接移入 HDS 标题构建槽会复现既有的「任务状态刷新后触摸命中丢失」（实测清除按钮会误触状态筛选、来源下拉不响应），因此只让 HDS 负责背景与滚动玻璃，浮层负责命中。
- 关闭沉浸光感、选择「无材质效果」或防窥生效时，`titleStyle` 回到透明 → 滚动后语义实色，且关闭模糊与热控。

## 实现位置

- `entry/src/main/ets/pages/Index.ets`：`titleStyle()`、`titleFallbackBlur()`。
- `entry/src/main/ets/util/HdsShellPolicy.ets`：新增 `wantsTitleGlass`，区分「用户想要玻璃」与「设备支持系统材质」。
- `entry/src/main/resources/{base,dark}/element/color.json` + `theme/Tokens.ets`：新增 `title_glass` 语义色。

## 验证

- `npm test`：413/413 通过。
- `./scripts/build.sh assembleHap`：通过。
- `./scripts/build.sh assembleHap -p module=entry@ohosTest -p product=default`：通过。
- 模拟器（127.0.0.1:5555，深色，默认字号）：
  - [图库静止](library-rest.jpeg)：标题栏透明，无玻璃背板。
  - [图库滚动](library-scrolled.jpeg)：标题下方图片透入并模糊，搜索 / 分段保持可读。
  - [任务滚动](tasks-scrolled.jpeg)：搜索与来源筛选下方出现模糊玻璃。
  - 任务页触摸回归：搜索框输入后，清除按钮可清空输入且不会误触状态筛选；搜索框与来源筛选保持可点。
- 浅色主题、横屏 / 分屏、1.3 / 2 倍字号、真机 `hdsMaterial` 与关闭光感回归未在本轮逐项复验。

## 边界

模拟器不渲染真正的 HDS 系统沉浸材质；本轮截图验证的是滚动模糊与语义玻璃色的降级路径。真机需要单独确认 `IMMERSIVE_GRADIENT_BLUR` 与系统材质的点光源表现。
