# 搜索框与设置下拉高度真机补验（2026-12-03）

## 包与设备

仅安装独立归档 `.screenshots/ui-control-height-20261203/packages/after/{main,test}.hap`，未从共享构建目录取包或重签。

- 主包 SHA256：`ef3aeaeed305673cf83e1dfdf8a8bd655e11af92616018a459dbadb3ce2c5ca6`
- 测试包 SHA256：`c7b769251d8e49e0a6acbc608d41f58c1cabbb166973da266f0a7fad1dd185c4`
- HUAWEI PLR-AL00，目标通过本机 `DEVICE_TARGET` 指定，OpenHarmony-7.0.0.111。重新探测在线、已解锁；UIContext 实测442.353×951.933vp、2.975px/vp。
- `ui-service.log`、`after-font2-result.json` 分别回读字体1与2，maxFontScale2、followsSystemFont=true。未改系统字号、密度或方向。

## 默认字号与2倍字号

| 控件 | 默认实测 | 2倍实测 | 观察 |
| --- | --- | --- | --- |
| 发现页地址输入 | 119px≈40vp | 143px≈48vp | 文字高度完整，横向空间不足时沿用省略语义 |
| 图库搜索 | 119px≈40vp | 143px≈48vp | 文字及图标未裁切 |
| 设置主题Select | 95px≈31.93vp | 143px≈48vp | 大字分行放置，原生箭头与文字可见 |
| 设置并发Select | 95px≈31.93vp | 不在首屏，不作独立尺寸结论 | 默认高度与主题Select一致 |

图库搜索实际占位由默认 `[35,492][1281,611]` 增至2倍 `[35,653][1281,796]`。实际下滑回顶后，“今天”分别从y730/y915开始，材质及必要间隔保留，日期与搜索没有重叠。图库上排Row默认 `[35,349][1281,468]` 高119px≈40vp、2倍 `[35,486][1281,629]` 高143px≈48vp；图标按钮本身两档均119px≈40vp并在增高行内居中，不以输入框缩小挤压图标。

从截图SearchField区域量化“搜索图片”实际深色字形：默认161×38px、2倍322×76px，字形确实放大，没有仅配置变大而实际字号不变的问题，见 `glyph-and-size.json`。`after-overview.jpeg` 为六个场景的检查总览；原始全尺寸截图、hierarchy 分别保留。

## 下拉交互

默认和2倍均从设置“跟随系统”展开原生选项，再依据当前hierarchy中的 **Option** 坐标实际点击原值“跟随系统”；选择后菜单关闭、设置保持原值，见 `after-f{1,2}-setting-menu`、`after-f{1,2}-menu-reselected`。原生菜单选项仍为系统48vp档，不将展开选项高度混为收起的Select高度。

未点击输入框唤起键盘，未接受首次输入法条款，未改动素材或下载参数。

## 数据与恢复

安装前、GUI结束及仅卸载测试模块后的整个live `download-state.json` 均与初始精确一致；8个素材ID及顺序不变、completed8、batches0，主题及全部原设置不变。读取来自正确路径 `/data/storage/el2/base/haps/entry/files/download-state.json`，证据 `initial-state.json`、`preinstall-state.json`、`postgui-state.json`、`final-state.json` 及 `data-integrity.json`。

`ui-restore` 已回读字体1/max2/followsSystemFont=true/全屏status1。仅执行 `bm uninstall -n com.example.imagedownloader -m entry_test -k` 保留主应用及数据，主应用重启成功，最后停在设置页。未创建QA素材、未修改/保存/删除用户原图。

本轮只补验受影响控件和几何，未重跑全量209项原生回归。构建与390项宿主测试由主代理另行记录，不将其替代本报告真机GUI证据。

## 证据位置

所有原始截图、hierarchy、遥测及state位于 Git 忽略目录 `.screenshots/ui-control-height-20261203/real/`，操作记录为该目录 `SESSION.md`；此报告没有将截图上传到外部服务。

## 构建与宿主复验

- 主包构建通过：4s993ms；ohosTest测试包构建通过：3s726ms。
- 全工作区宿主测试390/390通过；最终图库控制行补入40vp图标高度后，受影响UI几何用例11/11复验通过。
- 资源生成同步、仓库守卫及`git diff --check`通过；代码复核无剩余P1/P2。
- 规范已区分普通输入框48vp、搜索/地址40vp、设置下拉收起32vp，原型及标题/列表占位同步。展开选项继续由系统布局，不为缩小收起控件重写菜单交互。
- 构建与测试日志位于`.screenshots/ui-control-height-20261203/`。实施验收阶段未提交或推送，其他未提交业务改动保留。

## 提交范围复验

本次只提交高度调整、同源几何、规范/原型、对应宿主用例及本报告，共13个文件。AGENT与DiscoverScreen混合文件按差异拆分，选择范围与下载落点业务修改保留在工作区。

从暂存区导出独立源码副本：宿主测试369/369通过，主包全量构建20s467ms通过。上文390项是完整工作区的宿主结果，包含未提交业务用例；真机证据对应上文归档包，未将其冒充为拆分后独立包的设备回归。独立复验日志位于`.screenshots/ui-control-height-20261203/commit-checks/`。本次不包含推送。
