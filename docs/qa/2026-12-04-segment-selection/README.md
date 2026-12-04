# 图片结果页分段控件选中背景

## 原因与调整

- 深色主题的 `seg_on` 与分段底板同为 `#252830`，选中项只有文字变色，背景不可辨。
- 将深色 `seg_on` 调整为 `#3B4962`，浅色仍为白色；公共 `AppSegmentButton` 继续使用原有语义令牌，结果筛选与下载方式分段同步获益。
- 更新生成的原型调色板，并让原型选中态统一读取 `--seg-on`。

## 验证

- `node scripts/sync-ui-tokens.cjs` 与 `./scripts/build.sh assembleHap` 通过。
- 模拟器默认字号：深色“全部”及切换后的“大图”均有清晰选中背景；浅色“大图”保持白色选中背景。测试后已恢复应用的深色主题。
- [原浅色](before-light.png) · [原深色](before-dark.png) · [深色全部](after-dark-all.jpeg) · [深色大图](after-dark-large.jpeg) · [浅色大图](after-light-large.jpeg)。原图与模拟器截图像素尺寸不同，仅核对选中状态。

320、600、840vp、横屏、分屏、大字号、材质开关及真机尚未复测。
