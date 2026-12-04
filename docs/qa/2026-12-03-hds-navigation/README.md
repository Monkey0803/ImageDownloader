# HdsNavigation 标题栏替换与验证（2026-12-03）

## 实现

根外壳改用 `HdsNavigation`，复用同一个 `NavPathStack`、底部 `HdsTabs` 和批量子页 `HdsNavDestination`。发现页保留原地址栏浮层和防窥隐藏分支。

标题背板由 HDS `TitleBarStyleOptions` 和当前页签 `bindToScrollable` 管理：初始透明，使用从各页实际原点开始的 20vp `GRADIENT_BLUR`（List / WaterFlow 的原点为负 contentStartOffset，Scroll 为0）；材质不可用时显式禁用普通模糊与热控，改用 COMMON_BLUR 的滚动样式切换并回退语义背景色，底栏同时禁用模糊，并用现有标签背景拼成实色胶囊；附加区复用原 Column 补语义底色，不增加材质层或布局占位。设置 `maskExtraHeight: 0`，由 HDS 根据整个 TitleBar（包含 bottomBuilder）绘制，不向内容区附加蒙层，不再在自定义标题中绘制额外 `systemMaterial` 背板，也不再维护三份手动滚动进度。

HDS MINI 主标题槽固定为 56vp，这是系统 API 尺寸例外。标题与原操作组件放入 `stackBuilder`；默认字号下主副标题放在同槽，行高放大后超出槽高时，把副标题移入可设高度的 `bottomBuilder`。图库分段与 Search 始终在 bottomBuilder。`ScreenMetrics` 为标题、附加区、列表原点与提示位置提供统一几何，字号保持 fp，不压缩文字。设置默认标题由原 48vp 改为系统 56vp，同时取消正文重复的 8vp 标题间距，保持默认首屏内容原点不变；任务、图库默认主标题区由 64vp 改为 56vp。

## 候选与选择依据

- 候选 1 使用 HDS 内置主标题。在独占 320vp 模拟器中，应用字号回读 1/1.3/2 均成功，但设置主标题实际深色字形三档均为 149×71px，未随字号变化。该方案未通过，未作为最终实现。
- 候选 2 改用上述 stackBuilder / bottomBuilder 分区。相同窗口下，设置主标题实际字形为 114×53、148×71、228×108px；2 倍字号标题完整放入 56vp 槽。图库 Search / Select 的稳定截图可见且未被裁切。
- 早期候选 2 图库截图曾取到过渡帧，与稍后 hierarchy 不一致；验收采用后续 `stable` 截图，不用 hierarchy 替代实际视觉观察。
- final 候选清理无消费者的手工滚动进度回调；final2 进一步消除设置正文重复的 8vp 标题间距，保持默认首屏原点。final2 的深色材质关闭检查发现 `MaterialType.NONE` 不能同时关闭 HDS 默认普通模糊，final3 增加显式 `BlurStrategy.DISABLE` 与热控关闭，Tabs 同步补实色背景；final3 已确认标题开关恢复正常。随后发现默认系统蒙层仅覆盖主槽、浮动底栏仍半透明，final4 将蒙层扩展值改为实际附加区高度，并在原页签标签上绘制语义实色填充拼成胶囊；未增加布局或事件层。final4 随后确认短滚动时 HDS 没有归一 List / WaterFlow 的负原点，且标签圆角的默认裁剪影响大字号边缘文字。final5 将渐变阈值对齐同一 contentStartOffset 的负值，并显式 clip(false) 保留背景圆角而不裁子文字；final5 已证实负原点阈值与底栏修正生效；关闭材质时附加区仍未被原生样式铺满，final6 为原 Column 补全高度与语义底色。final6 的开启态图片又证实附加蒙层使标题下方日期/图片模糊，先前“附加区未覆盖”的推断混入了负原点未触发问题，不能作为增加蒙层的依据。final7 保留负阈值与实色降级修正，将 maskExtraHeight 恢复0，final7 已通过严格同位置（仅差1px）边界复验：TitleBar内模糊，区外日期/图片清晰；关闭材质时扩展区与底栏实色。原生全量209/209通过，具体证据及未测边界见设备记录。最终设备结果以 [设备记录](device-results.md) 中的包版本和范围为准。

## 静态检查与构建

| 检查 | 结果 |
| --- | --- |
| `npm test` | 395/395，通过，无失败或跳过 |
| 标题几何、UI 规范、缩略图动效专项 | 20/20，通过 |
| final7 模拟器原生全量测试 | 209/209，通过，无失败、错误或忽略 |
| `./scripts/build.sh assembleHap` | 通过，4s782ms |
| `./scripts/build.sh assembleHap -p module=entry@ohosTest -p product=default` | 通过，5s180ms |
| 独立代码及测试复审 | 通过，无剩余高置信 P1/P2 |
| `git diff --check` | 通过 |

保留既有 SDK / 依赖警告，不表示零警告。构建与测试针对共享工作区完整状态，包含本轮之前已有的其他功能改动，不能当作那些改动的独立提交验证。日志在本目录。

最终主包 SHA256：`553283d7a4be756c3e7813463b64b1817028962e7f8f4feb9fbd5018bf2960bf`。

最终测试包 SHA256：`22cf116c29bcc8c40636bd234206fad527da4fb8bd88e2aa179aea292e103c29`。

归档包与截图在 Git 忽略目录 `.screenshots/hds-navigation-20261203/`，不可随仓库下载。默认几何原型已同步 56vp；HTML 原型不模拟设备上的系统字体倍率与 bottomBuilder 迁移，不能替代应用验收。
