# 选择范围与下载目标：设备验证记录

日期：2026-12-03（Asia/Shanghai）。结论：**设备环境阻塞；没有取得本轮 UI 或原生测试通过证据。** 主包/测试包构建以及宿主测试结果由实现报告另列，不能替代这里的设备验收。

## 验证范围

计划检查：筛选后保留隐藏选择及隐藏数量；清空全部使所有选择归零；查看已选清除其他筛选，取消选择后实际移除网格图片；下载确认页显示隐藏数量；窄屏下“全选当前 / 反选当前 / 清空全部”及新增说明无重叠；运行含 SaveReceipt 往返用例的 ohosTest。

上述项目均**未完成设备验收**，不应标记通过。未接触真机、真实相册或目录授权。

## 隔离实例及启动结果

设备工具：本会话没有 DeviceInteraction 工具，读取 device-interaction 与 deveco-studio-emulator 技能后使用项目既有 HDC / emulator CLI 回退；执行技能 setup。技能 start-emulator.js 在 macOS 上仍检查 Emulator.exe，启动失败后按文档使用 emulator -start。

- `Codex_ImageDownloader_Selection_20261203`：本轮新建，HarmonyOS 7.0.0(26.0.0) Release。首次冷启动约90秒无可用 HDC/显示，停止后再以 noWindow 重启。第二次进程 PID 75228，命令含专属实例名；lsof 明确其监听 `127.0.0.1:5555`，软件版本为 7.0.0.107。确认这一映射后才在该端口安装最终主包和测试包，两者安装成功。系统长期处于初始化状态：早期 bm/install 返回 failed to execute；最终 bm 已可用，但启动 EntryAbility 报 `10106102`（screen locked），模拟器日志多次显示 `Emulator display is not ready`。没有生成有效应用截图或层级。
- `Codex_ImageDownloader_Selection6_20261203`：本轮新建，HarmonyOS 6.1.0(23) Release，2 GiB。PID 69481，lsof 确认监听 `127.0.0.1:5561`。启动后主包安装返回 `9568297`（设备 SDK 过旧），与当前目标 API 26 不匹配；未更改工程 SDK 或签名，随后停止该实例。

证据在 Git 忽略目录 `.screenshots/selection-destination-20261203/`：`environment.txt` 保存自有7.0实例 PID/命令/端口/版本映射，`emulator7.log` / `emulator6.log` 保存启动日志，`final-readiness.txt` 保存最后一次系统就绪检查。`01-launch.json` 为失败采集留下的空文件，不是有效层级证据；没有 UI 截图通过证据。

## 原生测试尝试

在已证明归属的 `5555` 安装 `entry-ohosTest-signed.hap` 成功，尝试：

```text
aa test -b com.example.imagedownloader -m entry_test -s unittest OpenHarmonyTestRunner -s timeout 60000
```

结果文件 `ohostest.txt` 返回 `TestFinished-ResultCode: -2`、`TestAbility onDestroy unexpectedly!`，没有可用逐项测试结果。测试期间另一次 EntryAbility 启动尝试也因屏幕锁被拒绝；这次运行不能作为独立有效套件结果，也不能据此认定生产代码有缺陷。SaveReceipt 两个新原生用例未获得设备通过证据。

## 设备归属偏差

在6.1实例启动阶段，另一个任务同时新增了 `127.0.0.1:5559`。验证代理曾根据“新出现的端口”误认为它是自有实例，安装了 ImageDownloader 主包；EntryAbility 启动被屏幕锁拒绝。随后 lsof 确认 `5559` 实际属于 `Codex_TwoFactor_UI_20261203`（PID 85733），立即停止对该端口的一切操作，未点击、未修改该任务数据，也未擅自卸载应用。已向主代理披露，由主代理向用户说明。该偏差不计入本轮验证证据。后续使用了 PID、实例命令和监听端口的明确关联。

## 清理及待补验收

- 自有7.0实例上的整个 ImageDownloader bundle（含测试模块）卸载成功，保留卸载输出 `cleanup.txt`；两台自有实例均停止。
- 自有本地夹具服务（仅127.0.0.1:18793）已停止，未建立设备端口转发，没有图片被下载或写入相册。
- 未重启全局 HDC，未停止其他模拟器，未操作真机。自有实例配置和证据保留，方便定位启动问题。
- 待在正常完成系统初始化、可解锁且可取得截图/层级的独立 API26 模拟器或经授权设备重跑上述全部 UI 场景和 ohosTest；窄屏文案布局、已选取消后的网格更新及确认页隐藏数量目前均待验。
