# 预览图片横屏验证（2026-12-04）

## 改动

全屏图片预览期间，方向策略从 `window.Orientation.AUTO_ROTATION_RESTRICTED` 改为
`window.Orientation.AUTO_ROTATION`：预览不受控制中心「旋转锁定」影响，手机横握即横屏；
退出预览恢复进入前的方向偏好。图库/任务大图（`Viewer`）与发现页/批量预览
（`DiscoverPreview`）共用 `service/PreviewOrientation`，调用方未改动。

不包含：按图片宽高自动转屏、预览内旋转按钮、编辑页与主页面方向策略、横屏布局重排。

## 构建与宿主测试

- HAP SHA-256：`6f1aa54a65c770da8b8a746949ae987ea4020919627992d4110a2d15676cdcc8`
- `devecocli check arkts entry/src/main/ets/service/PreviewOrientation.ets`：无错误
- `npm test`：414 / 414 通过
  - `preview rotation ignores the control-panel lock and restores it on exit`
  - `fold change re-applies unrestricted preview rotation and still restores the lock`
- `DEVECO=/Applications/DevEco-Studio.app ./scripts/build.sh assembleHap`：BUILD SUCCESSFUL

## 真机验证

设备：HUAWEI PLR-AL00（API 26，HarmonyOS `7.0.0.111(SP12C00E111R7P3)`），1316×2832。
系统控制中心「旋转锁定」保持开启（黄色高亮），见
[旋转锁开启证据](../../../.screenshots/preview-landscape-rotation-lock-on.jpeg)。

| 步骤 | 结果 | 证据 |
|---|---|---|
| 进入图库大图预览（竖屏） | 预览竖屏显示，标题、页码、关闭、底栏完整可操作 | [竖屏预览](../../../.screenshots/preview-landscape-portrait.jpeg) |
| 保持预览，把手机横过来 | 预览进入横屏（截图为 2000×924），标题、页码 1/9、详情、关闭、存相册/分享/更多均在位 | [横屏预览](../../../.screenshots/preview-landscape-landscape.jpeg) |
| 点击右上角关闭预览 | 返回图库并恢复竖屏，控制中心旋转锁未被改动 | [退出恢复](../../../.screenshots/preview-landscape-exit.jpeg) |

以上说明预览期间确实忽略了系统旋转锁；退出后应用恢复原方向偏好。

## 未覆盖 / 边界

- **发现页 / 批量预览**：未单独构造网页数据做真机横屏操作；与 `Viewer` 共用
  `PreviewOrientation.enter/leave`，宿主测试覆盖服务本身，设备结论只对 `Viewer` 直接成立。
- **折展重选**：宿主测试覆盖 `UNSPECIFIED → AUTO_ROTATION` 的调用序列；未做折叠屏真机折展。
- **横屏长图 / GIF / 透明图 / 双图对比**：本次只用普通静图验证了方向与基础控件，未逐项复测
  横屏阅读栏、动图控制、四背景和对比左右布局。
- **分屏 / 悬浮窗**：系统可能忽略应用方向偏好，未验证。
- **从主页直接横握进入预览**：未单独采集「主页竖屏、手机已横握时打开预览」的截图；该路径复用同一
  `AUTO_ROTATION` 偏好，未发现代码分支差异。

## 数据与设备状态

- 覆盖安装，未清应用数据；只进行了图库浏览和方向切换，没有下载、删除、改名或写入用户文件。
- 截图含用户自有图片，只保存在本地忽略目录 `.screenshots/`，不随仓库提交。
- 未安装 `entry_test`，无需卸载测试模块；验证结束后应用仍在图库页，旋转锁保持开启。
