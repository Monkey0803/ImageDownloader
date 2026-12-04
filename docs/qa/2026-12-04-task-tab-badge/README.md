# 移除任务 Tab 角标

## 调整

- 移除底部任务 Tab 的进行中数字和“完成”角标；任务页标题、筛选分组与列表继续展示任务数量和状态。
- 同步原型，清除只为任务 Tab 角标使用的数据计算、标记与样式。

## 验证

- `./scripts/build.sh assembleHap`：BUILD SUCCESSFUL。
- 静态检查：底部 Tab 不再读取 `running` 或 `justCompleted`，原型不再传递或渲染 `badge`。
- 模拟器深色主题、默认字号：任务页“已结束 12”仍可见，底部任务图标无角标。进行中状态的移除由同一无条件 Tab 渲染路径覆盖，未另行创建下载任务复测。
- [原进行中角标](before-running.png) · [原完成角标](before-completed.png) · [调整后](after-completed.jpeg)。原图与模拟器截图像素尺寸不同，仅核对任务 Tab 角标。

浅色主题、大字号、横屏、分屏与真机尚未复测。
