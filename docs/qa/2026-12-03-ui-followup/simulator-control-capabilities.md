# 模拟器窗口与字号控制能力盘点

本轮仅操作 `127.0.0.1:5555`。没有操作其他模拟器、真实设备，没有修改应用源码或执行构建。

## 原状态

原状态证据：`.screenshots/ui-followup-20261203/simulator/original-state.json`。

- 屏幕：2880×1920 px。
- 应用层级边界：`[960,86][1920,1920]`，系统 WindowManager 的主窗口为 `[960,0,960,1920]`，存在兼容窗口。
- 系统字体大小为标准（滑条档位 2），字体粗细为 1，显示大小缩放为 1。
- 应用主题为跟随系统。
- 当前逻辑宽度 vp 尚待应用 UIContext 实测；不得仅用 DisplayManager 的物理密度换算兼容窗口后，宣称已覆盖 320/360/600/840 vp。

## 设备命令能力

`wm` 命令不存在。`hidumper -s WindowManagerService -a -h` 仅提供窗口信息读取；没有列出设置窗口大小命令。`aa start -h` 有窗口宽高参数，但没有足够证据证明这些参数能绕过当前兼容窗口约束，因此本轮没有以猜测参数进行调整。

系统字体界面只暴露 1–5 的离散档位，不提供精确比例输入。此前特大档 5 的文字几何约为标准的 1.45 倍，不能称为 2 倍验证。

## 可复用 SDK API

已核对当前 DevEco 本地 SDK：`/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/ets/api/`。

- `application/ApplicationContext.d.ts` 的 `setFontSizeScale(number)`（API 13）支持本应用精确字号比例，须主线程调用，受应用 `fontSizeMaxScale` 限制。可由 opt-in 测试使用 1、1.3、2，并记录实际 Configuration 与 UI 几何，结束恢复。
- `@ohos.window.d.ts` 的 `recover()`（API 11）可将主窗口恢复为浮窗；设备或窗口不支持时会抛错。
- `Window.resizeAsync()` 接受 px，支持浮窗/freeform，其他模式可能失败或不生效。
- `getWindowLimits()` 返回 px 限制；API 22 的 `getWindowLimitsVP()` 返回 vp 限制。
- `setWindowLimits()` 返回应用限制与系统限制的交集；不能据此宣称可突破系统最小尺寸。
- `window.getUIContext()` 的单位换算应作为实际 vp 证据，先 `vp2px(目标宽度)`，调整后读回 `getWindowProperties().windowRect` 与 `px2vp(实际宽度)`，并记录内容区安全边距。
- `application/AbilityDelegator.d.ts` 的 monitor 可获得 UIAbility；建议监测真实 EntryAbility，再对其实际主窗口进行测试。若用测试子窗口加载真实页面，应明确其是同页面布局验收，不等同主窗口自由缩放通过。

## 当前结论

精确字号有公共运行时 API；精确窗口矩阵需通过 opt-in 测试 API 进一步实测浮窗支持与系统尺寸限制。尚未验证精确 320/360/600/840 vp 或 1/1.3/2 全矩阵。
