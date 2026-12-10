/*
 * Copyright (c) 2026 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { uiMotion } from '../service/UiMotionController';
import { safeArea } from '../service/SafeAreaController';
import { SystemBars } from '../service/SystemBars';
import { foldState } from '../service/FoldState';
import { DownloadStore } from '../service/DownloadStore';
import { ShareInbox } from '../service/ShareInbox';
import { WidgetLaunch } from '../service/WidgetLaunch';
import { PreviewReadingStore } from '../service/PreviewReadingStore';
import { PREVIEW_LIFECYCLE } from '../model/PreviewLifecycle';
import { LIBRARY_CATALOG } from '../service/LibraryCatalog';
import { FloatDownload } from '../service/FloatDownload';
import { appLock } from '../service/AppLockService';
import { SiteSession } from '../service/SiteSession';
import { Toast } from '@monkey0803/toast-kit';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  /** 主窗口引用；避让区与键盘监听由 SafeAreaController 统一持有。 */
  private mainWindow: window.Window | undefined = undefined;
  private windowStageRequest: number = 0;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.updateFontScale(this.context.config);
    uiMotion.attach();
    PreviewReadingStore.initialize(this.context.filesDir);
    SiteSession.initialize(this.context.filesDir);
    LIBRARY_CATALOG.initialize(this.context.filesDir).catch((): void => {
      // Index listens to the catalog and presents its recoverable read error.
    });
    hilog.info(DOMAIN, 'testTag', 'Ability onCreate, bundleName: %{public}s, launchReason: %{public}d',
      want.bundleName ?? '', launchParam.launchReason);
    try {
      // 预加载 ArkWeb 内核并关闭 web 调试，缩短首个页面加载耗时
      webview.WebviewController.initializeWebEngine();
      webview.WebviewController.setWebDebuggingAccess(false);
      SiteSession.sweepTransient();
      SiteSession.restoreXSession();
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to initialize web engine. Cause: %{public}s', JSON.stringify(err));
    }
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    ShareInbox.receive(want);
    WidgetLaunch.receive(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    ShareInbox.receive(want);
    WidgetLaunch.receive(want);
  }

  onConfigurationUpdate(config: Configuration): void {
    this.updateFontScale(config);
    SystemBars.refreshTheme(this.context);
  }

  private updateFontScale(config: Configuration): void {
    safeArea.updateFontScale(config.fontSizeScale ?? 1);
  }

  onDestroy(): void {
    uiMotion.detach();
    Toast.release();
    FloatDownload.stop();
    PREVIEW_LIFECYCLE.setForeground(false);
    PreviewReadingStore.flush();
    // 页面已经不在了，但商店里可能还挂着「待存相册」的防抖定时器与合并写盘的定时器：
    // 前者会在别的应用上弹系统确认框，后者会让最后一次进度没落盘。
    DownloadStore.shutdown();
    SiteSession.flushCookies();
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');
    Toast.init(windowStage);
    const request: number = ++this.windowStageRequest;

    windowStage.loadContent('pages/Index', (err) => {
      if (request !== this.windowStageRequest) { return; }
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      // UIContext 在内容挂载后才保证可用；此时读取并订阅避让，避免冷启动的无效测量。
      this.publishInsets(windowStage);
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  /**
   * Observe live avoid areas without changing the window's layout mode.
   * Page roots extend their backgrounds with expandSafeArea; HDS owns title avoidance,
   * and custom overlays use the same measured inset values exactly once.
   */
  private publishInsets(windowStage: window.WindowStage): void {
    try {
      const main: window.Window = windowStage.getMainWindowSync();
      this.mainWindow = main;
      safeArea.attach(main);
      SystemBars.refreshTheme(this.context);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to read the main window. Cause: %{public}s', JSON.stringify(err));
    }
    // 折展信号只用来选悬停分支；窗口尺寸仍以 onSizeChange / windowSizeChange 为准。
    foldState.attach(this.context).catch((error: Object): void => {
      hilog.error(DOMAIN, 'testTag', 'Failed to watch fold state. Cause: %{public}s', JSON.stringify(error));
    });
  }

  onWindowStageDestroy(): void {
    // Ignore a late loadContent callback after this stage has been destroyed.
    this.windowStageRequest++;
    foldState.detach();
    if (this.mainWindow !== undefined) {
      try {
        safeArea.detach();
      } catch (err) {
        hilog.error(DOMAIN, 'testTag', 'Failed to unwatch the window. Cause: %{public}s', JSON.stringify(err));
      }
      this.mainWindow = undefined;
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    this.updateFontScale(this.context.config);
    SystemBars.refreshTheme(this.context);
    uiMotion.refresh();
    appLock.onForeground();
    PREVIEW_LIFECYCLE.setForeground(true);
    DownloadStore.setForeground(true);
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    appLock.onBackground();
    PREVIEW_LIFECYCLE.setForeground(false);
    PreviewReadingStore.flush();
    DownloadStore.setForeground(false);
    if (!SiteSession.flushCookies()) {
      hilog.error(DOMAIN, 'testTag', 'Failed to persist ArkWeb cookies on background');
    }
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}
