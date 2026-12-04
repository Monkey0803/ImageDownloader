# 批量链接页 HDS 工具栏验收（2026-12-04）

批量审核页的“加入任务”和解析期间的“停止解析”移入 `HdsNavDestination.toolbarConfiguration`。编辑态、网页处理态和防窥时隐藏工具栏；审核列表不再为旧操作行留出高度。工具栏内容不添加纵向内边距，底部手势区域仍由 HDS 避让。

## 检查

- `npm test`：412/412 通过。
- `./scripts/build.sh assembleHap`：通过。
- `./scripts/build.sh assembleHap -p module=entry@ohosTest -p product=default`：通过。
- 模拟器 `127.0.0.1:5555`：本地单图夹具进入批量审核，截图确认按钮在 HDS 工具栏内，列表延伸到工具栏上沿；`BatchPagesUi` 1/1 通过，没有实际加入下载任务。
- `git diff --check`：通过。

[审核页深色主题截图](review-dark.jpeg)。旧版单图截图见[导航栈验收](../2026-12-04-hds-navigation-stack/batch-review.png)；两张截图的主题和可加入数量不同，不作为严格的同场景前后尺寸对照。用户提供的红框截图覆盖多图场景。

320/600/840vp、浅色主题、1.3/2 倍字号、横屏/分屏、键盘与真机尚未验证。原型目前没有批量链接页面，对应交互在原型中无可更新的页面。
