# 图片结果筛选面板验收

## 改动

- 将“更多筛选”入口移到 HDS 标题栏的搜索框右侧，快速分类行只保留分类选项。
- 使用公共 `AppSheet` 展示“取图与命名”和“结果筛选”；筛选状态继续由原有 Discover ViewModel 管理，修改后立即生效。
- 面板支持滚动与键盘避让，关闭和系统返回回到图片结果页；应用原型同步更新。

## 验证

| 项目 | 结果 |
| --- | --- |
| 宿主测试 `npm test` | 412/412 通过 |
| ArkTS `./scripts/build.sh assembleHap` | BUILD SUCCESSFUL |
| 原型 JSX 语法解析 | `data.jsx`、`ui.jsx`、`screen-discover.jsx` 通过 |
| 模拟器深色主题、默认字号 | 标题栏入口、面板分组与滚动、URL 筛选即时生效、清除筛选、系统返回关闭面板均通过 |
| 输入法遮挡 | URL 输入框获得焦点时，面板移至键盘上方，输入框及关闭按钮仍可见 |

## 截图

- [改造前参考图](before.png)：用户提供的旧版展开页面；非同数据、同窗口的严格对照。
- [结果页](result.jpeg)
- [筛选面板](sheet.jpeg)
- [键盘展开](keyboard.jpeg)
- [筛选为零结果](filtered.jpeg)

## 尚未覆盖

320、600、840vp、横屏与分屏、浅色主题、材质关闭、1.3 倍与 2 倍字号及真机尚未验证；截图仅证明当前模拟器场景。

## 滚动条避让复测

用户截图中，面板滚动条压住了右侧下拉箭头。列表内容右侧新增 16vp 避让，原型同步留白。模拟器深色主题、默认字号下，滚动条与“取图方式”“文件命名”“排序”“格式”下拉控件保持间隔；面板滚动与格式菜单打开正常。ArkTS `assembleHap` 构建通过。

- [问题截图](scrollbar-before.png)
- [修复后面板顶部](scrollbar-after.jpeg)
- [修复后滚动到结果筛选](scrollbar-scrolled.jpeg)

## 键盘遮挡复测

用户截图中，键盘弹出后“来源 URL”输入框被压在键盘下。现在尺寸和 URL 输入框获得焦点时会滚到列表底部，键盘使面板缩小时再次校正滚动位置，并为输入框保留可滚动空间。模拟器深色主题、默认字号下，数字键盘和文字键盘完全展开后，输入框与光标完整可见；切换输入、输入文本和关闭面板均正常。ArkTS `assembleHap` 构建与原型 JSX 语法检查通过。

- [问题截图](keyboard-obscured-before.png)
- [修复后键盘展开](keyboard-visible-after.jpeg)
- [修复后尺寸输入](keyboard-width-visible.jpeg)
