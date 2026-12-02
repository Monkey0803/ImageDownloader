# 2026-12-02 P0–P2 设备验收

本报告保留模拟器阶段的结果和故障边界。后续真机连续翻图、逐帧 P95、20 张 GIF 与功耗对照见[真机验收报告](2026-12-02-real-device-acceptance.md)。

## 环境与证据边界

- 独立创建 `Codex_ImageDownloader_P0P2`，Mate X7 折叠模拟器，公开版 HarmonyOS 7.0.0.107 / API 26，3 GiB 内存，展开 2210×2416、折叠 1080×2444；所有业务数据为本轮受控夹具。
- 连接的 PLR-AL00 真机只读取型号和 API，没有安装、启动、改动图片或改变设置；本报告没有真机验收结论。
- 实际截图、UI 层级、原生测试输出和故障日志保存在忽略目录 `.screenshots/p0-p2-20261202/`。截图与进程/故障日志联合判定：高负载时 `dumpLayout` 曾返回旧桌面节点，单凭该层级不判定应用退出。
- 本轮设备工作已结束；未采集的帧时间、P95、耗电和真机结果不填推算数值。

## 原生测试

- 全套 `aa test`：207 项，Pass 207、Failure 0、Error 0、Ignore 0，ResultCode 0。
- 其中 `StatePersistenceNative` 包含 `async_progress_writes_real_utf8_bytes_and_leaves_no_temp_files` 与 `critical_commit_supersedes_inflight_progress_before_next_progress_commit`；真实 UTF-8 文件写入和关键同步事务抢先旧进度写入均通过。
- 测试完成卸载 `entry_test`（保留数据），force-stop 后从生产 `EntryAbility` 重启；发现页正常，没有残留 Hello World 测试页面。

## 已完成的模拟器交互

| 场景 | 实际结果 | 证据 |
|---|---|---|
| 受控图片扫描与下载 | media.html 扫出三张：三帧 640×480 GIF 和两张 800×600 JPEG；确认入队，服务端 GET 200；重启后图库仍为三张 | media-browser / media-review / library-media 层级 |
| GIF 双击缩放 | animation.gif 预览为 3/3；双击后从“暂停”变为“继续”，出现“适合屏幕” | gif-playing.jpeg、gif-zoom.jpeg、gif-doubletap.json |
| 放大后横向拖动 | 保持 animation.gif、3/3，没有误翻页 | gif-zoom-swipe.json |
| 继续播放 | 点击“继续”恢复为“暂停”，适合屏幕入口消失 | gif-resume.json |
| 折叠时预览重排 | 预览从 2210×2416 变为 1080×2444，仍是同一 GIF、3/3，底部操作重新排布且可见 | gif-folded.jpeg、gif-folded.json |

上述 GIF 与折叠检查使用主 HAP `62879f7c571357dd5bce517d08b51c0e842f6ecde3a8201bc28e17d8d594486d`。后续变化的任务摘要与批量排重须以最终包重新检查。

## 1000 图规模探针与发现的问题

- 受控 `gallery-1000.html` 含 1000 个独立 URL（同一张 800×600 JPEG 的不同查询参数），发现页实际扫描 1000 张，确认页显示可加入 1000、跳过 0，文件名预览从 `1.jpg` 递增。
- 主 HAP `898bdbdbd8c1a90bb7e1196ab23a1d9ead7bdbeac726d97559d4a0e274898014` 确认入队后出现 `THREAD_BLOCK_6S`，PID 6921 消失；故障记录 RSS 550524 kB，设备 Available 1371424 kB。首次堆栈抓取时目标进程已被杀，不能定位具体方法，也不能据此断言 OOM。
- 状态备份显示 1003 条记录（原有三张受控图加本批 1000 张），81 completed、2 running、920 queued，证明本次入队已持久化；不代表 1000 张下载已全部成功。
- 仅加阶段日志的诊断包 `ddb2a868fb4706479e59fdcb0c9904bc9bc41d5dae1d58bfcdd82612b281a23e` 复验：add 函数 before-create 7 ms、after-create 942 ms、after-notify 989 ms、after-pump 1153 ms。该耗时是诊断代码阶段耗时，不是界面首帧时间或 P95。
- 诊断包随后仍出现 `THREAD_BLOCK_6S`：PID 12747、RSS 865772 kB、设备 Available 1760952 kB。主线程在 `ArkUIVsyncTimeoutCheck` 中，栈为 ArkUI `addRef4IdInternal → runIdleTasks → clearBinding → startRecordDependencies → UpdateElement → updateUINodesSynchronously → onVSyncUpdate`。因此还须关注响应式依赖绑定与重绘，不能仅用入队函数耗时解释全部冻结。
- 目前尚未取得有效 1000 图图库的稳定 PSS 或帧 P95；冻结时 RSS 不作为通过基线。

## 待补验证

- 优化批量命名、排重后的诊断包 `89959edf6b5ae9b5c52cd98b7aa11288cb95a5d968baee4798b59caa0de2f7b0` 已复验1000入队：create阶段255 ms（before 29 / after 284），对照旧诊断935 ms；after-notify 441 ms、after-pump 2013 ms，系统启动任务时间有波动，不以单次总耗时宣称整体性能比例。随后约一分半没有新增本应用freeze，任务页能显示979项进行中，滚动到 `1 (977).jpg` 至 `1 (970).jpg`；两次PSS357348 / 498308 kB只是活动过程采样，尚不能称稳定内存。
- 1000张图库已载入并打开预览；连续翻图、100条以上任务的稳定PSS和帧时间仍待有效环境复验。
- 实况实际视频帧变化、双指捏合、悬停折痕避让；本次GIF双击、普通折叠和实况模式切换不替代这些结果。
- 20张动图同时滚动的内存/耗电对照未采集；本轮不能给缓存改动的设备内存收益比例。
- 真机性能、实际功耗、防窥 HIDE 回调仍需相应真机条件。

## 最终主包的小样本回归

主HAP `397d1d09842800882e668722877195016ad498fce6aa240da2473ae6bc2e3d78`：

- 精确删除本轮自有 `3.jpg` 后，图库显示“文件缺失”；打开预览 `2 / 3` 显示“重新下载 / 删除记录”。点击重新下载，恢复本地操作栏，状态为 completed、missingRecovery=false；原记录ID、finishedAt保持不变，receipt仍为app/local。
- 再次删除该自有原件后，点击“删除记录”，确认框明确无法从最近删除恢复、已导出副本不受影响；确认删除后跳到 `animation.gif`，计数变为 `2 / 2`。证据为 missing-preview-direct / missing-recovery-start / recovery-state-final / missing-delete-dialog / missing-delete-neighbor。
- 随后恢复本轮三条测试记录，未修改真机或其他项目的数据。
- 实况夹具 `sample.livp` 下载后打开为 `1 / 4`；双击切封面后UI树中的MovingPhoto节点消失、改为Image，点击头部实况切换后恢复MovingPhoto。证明模式切换，没有据此宣称实际视频帧变化或双指捏合通过。

## 冷启动后的最终原生与真实千图

- 模拟器系统故障后保留数据冷启动，确认仅三条自有记录，最新默认原生套件再次通过207/207、Failure 0、Error 0、Ignore 0、ResultCode 0；保留 `native-tests-final-clean.txt`。此前-2失败记录仍保留。
- 修正测试Context路径后，显式 `scaleFixture prepare` 成功1/1，创建1000个真实300×400 PNG并保存原状态备份；卸载entry_test、强停再启动生产包。最终图库共1003条记录（原三条中有一条故意缺失）；按日期分组首组956张，打开第一张显示 `scale-0001.png · 1 / 1003`。
- 主进程PID6989，图库PSS285244 kB、打开预览PSS294852 kB。两项是场景采样，没有独立重复样本或改前同环境对照，不称内存优化幅度或稳定峰值。
- 首次横向滑动后，UI层级抓取超过25秒，独立HDC的pidof/ls也未返回；模拟器宿主日志出现反复MacTaskCall timeout、hdc abnormal和GPU检查异常。此时没有取得有效逐帧数据，不能判定连续翻图验收通过，也不能仅据控制通道超时断言产品应用独立冻结。
- 已保留seed通过、千图预览截图/层级、PSS原始输出和emulator-scale-swipe-timeout.log。停止此失去响应的实例后保留数据冷启动，仅执行备份恢复与清理，没有继续规模手势。

## 历史环境故障与未通过的检查

- 此前一次默认原生复跑只进入首项StatePersistenceNative，随后报 `TestAbility onDestroy unexpectedly`，ResultCode -2；这次不能记作207通过。同期有本应用、EngineServiceAbility和Sceneboard冻结，记录与最初207通过并列保留。
- 原生ScaleFixture早期prepare因Context目录与生产模块目录不同，在读状态前报No such file；没有生成备份或种子。最终使用已有真实状态路径候选查找并继续检查自有来源后成功，未创建替代状态绕过校验。
- 公开镜像 `hdc smode` 拒绝root，调试shell可覆盖既有夹具状态、删除既有自有文件，但不能创建新目录；没有绕过该限制，1000本地图片改由显式参数的ohosTest生成。
- `hidumper -s 10 -a fpsCount`只返回全局刷新率计数；窗口 `imagedownloader0 fps` 没有逐帧时长记录，不能据此计算滑动P95。保留原始输出，不用截图或触控命令耗时替代帧时间。
- 15:47独立模拟器进程自行退出，Emulator.log记录Guest no response（31秒）→system freeze→minidump；10552无法重连。已保存emulator-system-freeze.log，随后保留数据冷启动恢复环境。

## 清理结果

- 最终 `scaleFixture restore` 成功1/1、Failure 0、Error 0：状态恢复为原三条自有测试记录、零scale记录，专用1000图目录与备份文件均删除。
- `entry_test` 已卸载，bundle dump确认不含该模块；生产入口重新启动后UI层级显示发现/任务/图库/设置与about:blank，没有Hello World。
- 自有HTTP 18782进程已停止；生产进程force-stop，自有模拟器已通过具名stop停止。保留AVD与宿主故障证据，未删除、停止或修改其他聊天的实例，未改真机用户图片。
- AVD原三条记录中一条仍为本轮故意制造的缺失原件测试记录；这是独立夹具状态，不是用户素材丢失。

## 环境干扰记录

独立实例在15:31左右被另一个聊天的TwoFactor原生测试使用（宿主存在针对该实例的 `aa test -b com.xiaohuihu.twofactor`，前台为TwoFactor）。发现后立即停止UI操作，没有停止对方测试或操作其应用数据；等待该进程自然结束后继续。此干扰发生在上面两份冻结日志之后，不能用它否定已经取得的冻结证据，也没有在干扰期间产生本项目通过结论。
