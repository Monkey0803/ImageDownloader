# 图库底部灰色遮罩移除（2026-12-03）

## 最终改动

仅删除 `LibraryScreen.ets` 的 `bottomFade()` builder 及其调用。该层覆盖整个底部，使用 `Color.Transparent → Palette.bg` 渐变。保留 HDS 导航胶囊的原始材质、尺寸、热控、握姿与页签切换配置，保留图库滚动占位及多选操作条。HTML 图库原型没有对应的额外渐变层，无需修改。

初始误判为 HDS 背板；修改 maskHeight、遮罩颜色、模糊策略与拆分胶囊的实验均未解决图库灰带，已全部撤回。对比任务页后定位到图库自身的渐变层；最终未替换原生导航。

## 验证

- 主包 `./scripts/build.sh assembleHap` 通过（8s55ms），仍有既有 API/依赖警告。
- 最终代码 `npm test`：382/382 通过，无失败或跳过。
- `git diff --check` 通过；独立代码复审无阻塞问题。
- 独立启动既有 Matrix840 平板模拟器，图库同场景前后对比：全宽灰带消失，原生胶囊仍可见；实际点击图库、任务页签切换成功，选中状态更新。
- 本次未重做完整窗口/字体/主题矩阵；截图不是硬件光感材质或真机防窥的验收证据，真机材质表现未复验。

## 证据

- 修改前： [图库](../../.screenshots/bottom-mask-wide-before.jpeg)
- 最终包： [图库](../../.screenshots/bottom-mask-final-fixed-gallery.jpeg)、[任务](../../.screenshots/bottom-mask-final-fixed-tasks.jpeg)
- 最终主包 SHA256：`d57471e9fec0ba1364c1a27c484c9303102d6ba02fab6da9043d394010fc765c`（记录后仅删除源码多余空行）。

截图位于 Git 忽略目录，留在本地工作区。保留本轮开始时已有的全部未提交改动，未提交或推送。

后续任务、图库、设置标题栏的沉浸光感改造与最终包验收另见 [标题栏验证记录](2026-12-03-titlebar-material.md)；本记录描述灰带移除时的独立验证包。
