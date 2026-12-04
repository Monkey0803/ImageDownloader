# HdsTabs 宽度收窄

默认悬浮底栏宽度调整为 240vp，2 倍字号为 256vp；继续使用 HdsTabs，保留原高度、字号、安全区和材质行为。宽度由资源令牌、ResponsiveLayout、ScreenMetrics 统一计算，并显式传入 HDS floating 的 small/medium/large barWidth。原型同步默认宽度。

## 构建与宿主检查

- `node --test scripts/test-ui-spec.cjs`：11/11 通过，包含 320/360/600/840vp × 1/1.3/2 字号宽度、居中和标签空间检查。
- `node scripts/sync-ui-tokens.cjs --check`、`git diff --check`：通过。
- `./scripts/build.sh assembleHap`：BUILD SUCCESSFUL。
- `./scripts/build.sh assembleHap -p module=entry@ohosTest -p product=default`：BUILD SUCCESSFUL。
- 两轮代码审查无待处理问题。

## 模拟器验证

实际窗口、文字、点击和材质回退取证见 [设备报告](device-results.md)。360vp 本轮仅宿主几何检查；未将其他会话正在使用的实例作为本轮设备证据。真机材质与握姿效果未在本轮验收。

构建与检查日志保存在本目录；安装包、同场景截图和层级位于 `.screenshots/hds-tabs-width-20261204/`。

## 提交快照验证

提交前按代码片段排除其他任务的选择、下载目标和完成提示改动，通过 `git checkout-index` 导出独立暂存快照后验证：

- `npm test`：384/384 通过，无失败或跳过。
- 主包构建：BUILD SUCCESSFUL，22s422ms。
- 测试包构建：BUILD SUCCESSFUL，7s186ms。

本节针对实际提交源码；前述模拟器结果针对验证时的完整工作区，未在独立快照上重跑设备矩阵。快照日志为 `commit-host-tests.log`、`commit-main-build.log`、`commit-test-build.log`。
