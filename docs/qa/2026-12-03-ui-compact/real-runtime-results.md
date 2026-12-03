# 紧凑 UI 真机验收（2026-12-03）

## 包与数据边界

仅安装本轮独立归档 `.screenshots/ui-compact-20261203/packages/after/{main,test}.hap`，未从共享 build 目录取包，也未重签。主包 SHA256 `776f92f9498295e577347f545564a9a3602f145082b5bdc5070eefd851bb5101`，测试包 `fd113f945df18974d6265c18b49744195ab75c67c1a8a401143189a2e316f091`。

HUAWEI PLR-AL00，目标由本机 `DEVICE_TARGET` 指定（具体连接地址仅保留在忽略的本地日志中）。安装前重新只读接收真实 live state（`/data/storage/el2/base/haps/entry/files/download-state.json`），8 个素材 ID、completed8、batches0 和原设置均与本轮初始一致。历史 `/base/files/` 文件不作为当前数据证据。未创建 QA 样例、未修改或保存原图、未接受首次输入法条款。

当前 UIContext 回读窗口 442.353×951.933vp、pxPerVp=2.975，精确应用字号 1/1.3/2，maxFontScale2、followsSystemFont=true。未调整系统字号、密度或屏幕方向。此设备不作为 320/360/600/840vp 矩阵的替代。

## 字号与真实尺寸

- 三档字号四个 root 均有截图与 hierarchy；以真实下滑回顶后的 `top-f{1,13,2}-{discover,tasks,library,settings}` 为统一起点。原 `after-*` 保留切字号继承旧滚动位置的过程证据。
- 原生图库“图片”标签实际蓝色字形为 66×33、85×43、131×66px（1/1.3/2），与配置一起验证字形实际放大；原始量化见 `native-segment-glyphs.json`。
- 默认 IconButton 高119px=40vp；发现页显式36vp图标按钮107px；任务 small Pill 高95px≈32vp；任务行尾显式38vp按钮113px。图库“选择”默认按钮高119px=40vp。Editor六工具各高131px≈44vp。
- 底部导航默认外框167px≈56vp，大字号190px≈64vp；允许随文字增高。标题、按钮、筛选、卡片和设置项更紧凑；任务首缩略图由旧926px上移至新771px，同数据同窗口默认字号下完整可见行数增加。

## 滚动位置与头部检查

切字号时任务、图库保留旧的滚动偏移。2倍字号直接切tab时，任务筛选位于标题材质背后，图库日期位于搜索背后；等待和重新切tab不回顶，不能以该状态声称内容起点合格。实际下滑回顶后任务筛选文字 y499..606，与副标题 y339..434 分离；图库“今天”移至y962..1093并完整显示。`after-f2-{tasks,library}-top` 记录复验，不覆盖原过程图。此现象对应正常滚动层遮挡，未据此修改源码。

## 预览、编辑与操作

- 原 LIVP Viewer、图片详情与关闭可用；原 WebP Viewer→详情→工具→编辑副本可进入，三档字号 Editor 标题/返回/保存及六工具可见。2倍标题单独一行，返回/保存下一行；真实点击返回成功。没有对用户原图绘制、保存、改名或删除。
- 图库2倍字号“选择→完成”、默认字号“选择→已选1/8→完成”实际点击可用；筛选面板可以打开和内部滚动。菜单标题、文字和下部控件随字号放大。
- 2倍字号任务真实滚到底，末项 `0.webp` 文件名/元数据/操作位于底部导航之上；元数据 y2229..2324，导航 y2520..2710，未被遮挡。
- 手动深色的应用正文与按钮清晰；系统状态栏时钟/信号/电池仍为黑色，在深背景下难读（`after-f2-dark-settings.jpeg`）。已反馈主代理，尚未判断为本轮引入；不将该项记为通过。主题随后恢复跟随系统。沉浸光感关闭与再开启也已检查，最后整个 download-state JSON 与安装前精确一致。
- 此轮按紧凑UI影响范围检查，不重做此前透明图/GIF/HDR/实况播放/编辑保存的完整格式回归；不对硬件防窥、握姿触发、峰值HDR亮度或功耗作通过结论。

## after-02 增量补验

最后补验使用新的不可变归档 `packages/after-02`：主包 SHA256 `10c2378dbf07963de4cd74cd275c1ee335251c592f5a1d27f823c8b040db15b2`，测试包 `7ef43f97893d246b4d839c11334dab7922fea30f76580050f5a59bba76bc8d74`。安装前整个 live state 仍与初始一致。根页面及 Editor 几何未变，因此保留前节完整矩阵，不将776f截图声称为10c2截图。

- 手动浅色→深色后，状态栏时钟、信号与电池随主题使用清晰前景；此前深色黑字已修复。原WebP Viewer打开/关闭返回深色后状态栏仍为白色，见 `after02-systembars-overview.jpeg`、`after02-viewer-overview.jpeg`。随后恢复跟随系统。
- 预览底部纵排工具默认 `[2606..2761]` 高155px≈52.1vp；2倍字号两行工具高286px≈96.1vp，单行高191px≈64.2vp，操作名称可完整阅读，未裁字。
- 从最近删除（13项）打开单项“永久删除”确认，确认文字呈危险红色，取消为品牌蓝。真实点击“取消”后13项仍在；未点击确认，也未恢复/删除任何条目，见 `after02-danger-confirm` 与 `after02-danger-canceled`。

## 全量回归与恢复

最终 after-02 测试包真机 **209/209**，Failure0、Error0、Ignore0，`TestFinished-ResultCode: 0`，见 `after02-native-regression.log`。

回归前、回归后及仅卸载 `entry_test -k` 后的整个 live `download-state.json` 均与初始精确一致；8个ID及顺序、completed8、batches0、主题及全部原开关未变。`after02-data-integrity.json` 保留明确的前后ID比较。

`ui-restore` 回读应用字号1、max2、followsSystemFont=true、全屏status1；手动主题已恢复system。只卸测试模块并保留数据后主App启动成功，最后位于设置页，截图 `after02-final-settings.jpeg`。无测试服务或本任务hdc测试进程残留。未创建QA样例、未向用户原图写入或保存。

## 证据

原始截图、hierarchy、命令与测试日志均位于 Git 忽略的 `.screenshots/ui-compact-20261203/real/`；`SESSION.md` 为操作记录。报告中的“通过”限于当前归档包和明确观察场景。
