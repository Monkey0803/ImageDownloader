# 下载失败处理验收（2026-12-09）

## 范围

独立 HarmonyOS 7.0.0 / API 26 手机模拟器 `CodexDownloadFailure`，通过 HDC `127.0.0.1:10011` 操作；原有 `127.0.0.1:5555` 实例未安装或操作。本地 `serve-batch-pages-fixture.cjs` 通过端口转发提供网页与图片，测试包为当前工作区构建的 `entry-default-signed.hap`。

## 结果

- `recovery.html` 选中 `flaky.png`，下载端先返回 503。任务页显示 `HTTP 503`、失败原因“服务器 1”、“服务器暂时不可用，请稍后重试”和“重试”操作。调用 `/recover` 将服务切到 200 后，点击同一任务“重试”，任务显示“1 KB · 刚刚”，并出现“1 张图片已保存到图库”；服务日志记录恢复后的 `GET /flaky.png`。
- `auth-recovery.html` 的 `auth-image.png` 未登录时返回 403。任务页显示 `HTTP 403`、失败原因“登录或权限 1”、登录/防盗链建议，以及“来源页”和“重试”。点击“来源页”回到应用内网页；在该网页地址栏打开 `/fixture-login`，服务返回 Cookie 并重定向回原页。回到任务页点击原任务“重试”后显示“1 KB · 刚刚”，失败汇总消失，服务日志记录新 `GET /auth-image.png`。
- 相关宿主用例 `agent failure without HTTP response gets a network retry`、`retry all failures respects source filter and skips changed records`：2/2 通过。主包 `assembleHap`：BUILD SUCCESSFUL。改动文件 `git diff --check` 通过。

## 边界

模拟器验证覆盖受控 503 与登录 Cookie 403 的恢复，以及对应任务页文案和按钮；未覆盖真实站点的防盗链策略、断网时系统失败回调、仅 Wi-Fi 等待、系统资源等待、真机权限与重启恢复。全量宿主测试仍被工作区其他未提交代码引入的 `@kit.AssetStoreKit` mock 缺失阻断，不能据此宣称全量通过。

验收后修正了等待文案：系统的 `WAITING` 不提供原因，非仅 Wi-Fi 任务改为“等待网络或系统资源，恢复后自动继续”；仅 Wi-Fi 任务显示策略等待，不断言当前一定断网。此文案修正仅通过 ArkTS 构建，未重新做设备截图。
