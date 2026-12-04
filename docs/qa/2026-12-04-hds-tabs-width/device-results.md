# HdsTabs 底栏宽度设备验收

状态：候选candidate1在本轮范围验收通过。320/600/840三窗口、三字号、材质on/off和四Tab点击均完成；未观察到本次收窄新增的裁字、切页或接缝缺陷。

## 设备与范围

沿用 device-interaction 工作流，以 HDC、现有 UiWindowControl 运行时回读、uitest 层级和系统截图交叉检查。连接器未提供 DeviceInteraction 会话能力；本轮不构建、不改生产源码。

启动前确认320/600/840专用实例isRunning=false；360已被其他会话启动，本轮未操作。按本轮Emulator进程的TCP LISTEN归属确认端口，不沿用上轮端口：

| 精确实例 | 本轮PID | HDC端口 | UIContext实测窗口 |
|---|---|---|---|
| Codex_ImageDownloader_Hds320_20261203 | 85506 | 5561 | 320×720vp，3px/vp |
| Codex_ImageDownloader_Hds600_20261203 | 85530 | 5557 | 600×800vp，2px/vp |
| Codex_ImageDownloader_Hds840_20261203 | 85563 | 5559 | 840×900vp，2px/vp |

各机使用已有空图库，不生成QA媒体，不做网络下载或媒体/native全套回归。证据根目录为 `.screenshots/hds-tabs-width-20261204/`。

## Baseline

使用expandSafeArea最终candidate7归档并复制到本轮packages/before：主包SHA256 `4d75853ae1f0ac810b7d5c1af4e62a42a240d16f140d2a3fdaa64365ff8af64e`，测试包 `d1f0cb0d956953265e2c8c0d293e0c71b593d8bd5b85cf1ad1f2f832955758d1`。

| 宽度 | 默认TabBar实际bounds(px) | 实际宽vp | 高vp |
|---|---|---|---|
| 320 | [36,1884][924,2052] | 296 | 56 |
| 600 | [328,1416][872,1528] | 272 | 56 |
| 840 | [568,1616][1112,1728] | 272 | 56 |

三者均居中。before-f10-{discover,settings,tasks,gallery}已留图/层级；已实际查看320/600默认图库，四个标签可见。运行时回读与bounds量化保存在各宽度telemetry及before-tab-bounds.json。

## 候选与实测结果

候选归档 `packages/candidate1`：main SHA256 `9bc57df3015f736a99daad4d4a0cae450f0ff1d14748d1d06ff5a4094ef6e268`，test `6df08e98ee1b431a6386e80ca2c0d990b12e0d3f871e42cfedc65bad0c3f0d1c`，安装前已核对。

| 窗口宽vp | 字号 | TabBar bounds(px) | 实宽vp | 高vp |
|---|---|---|---|---|
| 320 | 1 | [120,1884][840,2052] | 240 | 56 |
| 320 | 1.3 | [120,1884][840,2052] | 240 | 56 |
| 320 | 2 | [96,1860][864,2052] | 256 | 64 |
| 600 | 1 | [360,1416][840,1528] | 240 | 56 |
| 600 | 1.3 | [360,1416][840,1528] | 240 | 56 |
| 600 | 2 | [344,1400][856,1528] | 256 | 64 |
| 840 | 1 | [600,1616][1080,1728] | 240 | 56 |
| 840 | 1.3 | [600,1616][1080,1728] | 240 | 56 |
| 840 | 2 | [584,1600][1096,1728] | 256 | 64 |

三档均精确居中，宽度在材质on/off、切页后保持一致。各宽度bottom分别2052/1528/1728px，默认与1.3高56vp、2x高64vp；默认baseline和1.3原包补查的y边界一致，2x的64vp沿用原放大字号高度。

共检查72个状态（3窗口×3字号×材质on/off×4页）。四个标签逐个实际点击，树内selected与目标页一一匹配；设置/任务/图库主标题与切页目标一致，发现页返回正常。所有标签Text完整可见、origBounds与实际bounds相同，水平落在对应Cell内、竖向落在原有内层Label Column内。原生Cell保持clip(false)，未以裁剪维持高度。

原生左右padding保留12vp，实际Cell默认/1.3宽54vp、2x宽58vp；320文字宽约24.3/31.3/48.3vp，600/840约24/31.5/48.5vp，四个双字标签完整，无缩字或省略。完整每页Cell、内层Column、Text边界以及selected记录：`candidate1-tabbar-matrix.json`。

已实际查看320/600默认before、320默认off，以及三机1.3/2x的候选off截图；重点图为各宽度 `candidate1-f2-off-gallery.jpeg`、600 `candidate1-f1.3-off-settings.jpeg`。截图与层级交叉确认文字完整，不以配置回读替代视觉检查。

## 材质关闭与原生环带对照

九格off的四段标签背景均为不透明白色，前段右边界与后段左边界完全相同，无中缝；实际图像确认内层pill连续、首末圆角完整，标签中间不透正文。见 `off-label-background-seams.json`。每格均切回设置恢复材质开，并确认Toggle为true。

HDS原生外框与内层白pill之间保留约12vp环带，其边缘可见底层正文。仅600/1.3追加同字号、同设置首屏的原包off对照并实际查看：

| 包 | 外框x(px) | 内层白pill x(px) | 白pill y(px) |
|---|---|---|---|
| before | 328..872 | 352..848 | 1424..1536 |
| candidate1 | 360..840 | 384..816 | 1424..1536 |

两者均为左右12vp留边，原包已有同样环带，收窄后只改变横向范围。此项作为既有HDS外框表现保留，不误报为本次新增的标签透底，也不宣称整个原生外框实色。证据 `600/before-f1.3-compare-off-settings.{jpeg,json}`。完成对照后已恢复candidate1主包。

## 清理与验收边界

三机均恢复fontScale=1、材质开启、原跟随系统主题；恢复回读已保存。仅卸载entry_test，保留candidate1主包和已有应用数据。最终inspect均ids=[]、batches=0、settled=true；本轮未创建媒体或任务角标数据，未设置屏幕超时覆盖。

仅关闭本轮独占的Hds320/Hds600/Hds840三个精确实例；Hds360和5555其他实例未操作。最终状态保存在 `cleanup-instance-status.json`，各宽度保留restore、inspect、uninstall和最终主包截图。

本轮只验证底栏收窄的布局与切页，未扩展媒体/native全套、真机、横屏/分屏或深色材质验收；360由其他会话占用未设备复验，small分档有320实测覆盖。宿主/构建结果由主实现报告记录，不冒充本轮设备结果。
