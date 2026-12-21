import { abilityDelegatorRegistry } from '@kit.TestKit';
import { window } from '@kit.ArkUI';
import { fileIo as fs } from '@kit.CoreFileKit';
import { ViewerRequest } from '../../../main/ets/viewmodel/ViewerViewModel';

export class QaUiWindowCommand {
  id: string = '';
  operation: string = '';
  fontScale: number = 0;
  widthVp: number = 0;
  heightVp: number = 0;
  page: string = '';
  assetId: string = '';
  ids: string[] = [];
}

class QaUiWindowSnapshot {
  fontScale: number = 1;
  status: window.WindowStatusType = window.WindowStatusType.UNDEFINED;
  left: number = 0;
  top: number = 0;
  width: number = 0;
  height: number = 0;
  windowChanged: boolean = false;
}

class QaUiWindowTelemetry {
  widthVp: number = 0;
  heightVp: number = 0;
  pxPerVp: number = 0;
  fontScale: number = 1;
  maxFontScale: number = 1;
  followsSystemFont: boolean = false;
  layoutFullScreen: boolean = false;
  status: window.WindowStatusType = window.WindowStatusType.UNDEFINED;
  limits: window.WindowLimits | undefined = undefined;
  requestedWidthVp: number = 0;
  requestedFontScale: number = 0;
  resizeError: string = '';
}

/** Only loaded by the opt-in ohosTest runner; never included in the production entry point. */
export class QaUiWindowControl {
  private write(path: string, content: string): void {
    try {
      const file: fs.File = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      try { fs.writeSync(file.fd, content); } finally { fs.closeSync(file); }
    } catch (error) {
      console.error('UiWindowControl.write failed');
      throw error as Error;
    }
  }

  private sameRect(main: window.Window, original: QaUiWindowSnapshot): boolean {
    try {
      const rect: window.Rect = main.getWindowProperties().windowRect;
      return rect.left === original.left && rect.top === original.top
        && rect.width === original.width && rect.height === original.height;
    } catch (error) {
      console.error('UiWindowControl.sameRect failed');
      throw error as Error;
    }
  }

  private rememberOriginal(main: window.Window, fontScale: number, snapshotPath: string): void {
    try {
      if (fs.accessSync(snapshotPath)) { return; }
      const original: QaUiWindowSnapshot = new QaUiWindowSnapshot();
      const rect: window.Rect = main.getWindowProperties().windowRect;
      original.fontScale = fontScale;
      original.status = main.getWindowStatus();
      original.left = rect.left; original.top = rect.top; original.width = rect.width; original.height = rect.height;
      this.write(snapshotPath, JSON.stringify(original));
    } catch (error) {
      console.error('UiWindowControl.rememberOriginal failed');
      throw error as Error;
    }
  }

  async execute(command: QaUiWindowCommand, cache: string): Promise<string> {
    try {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const ability = await delegator.getCurrentTopAbility();
      if (ability.context.abilityInfo.name !== 'EntryAbility') {
        throw new Error('UI controls require the foreground EntryAbility');
      }
      const application = ability.context.getApplicationContext();
      const main: window.Window = await window.getLastWindow(ability.context);
      const context: UIContext = main.getUIContext();
      const snapshotPath: string = cache + '/ui-window-original.json';
      const telemetry: QaUiWindowTelemetry = new QaUiWindowTelemetry();
      if (command.operation === 'ui-configure') {
        if (![1, 1.3, 2].includes(command.fontScale)
          || !Number.isFinite(command.widthVp) || !Number.isFinite(command.heightVp)
          || command.widthVp < 0 || command.widthVp > 4096 || command.heightVp < 0 || command.heightVp > 4096) {
          throw new Error('Use fontScale 1/1.3/2 and finite nonnegative vp sizes up to 4096');
        }
        if (command.widthVp > 0 && ![window.WindowStatusType.FULL_SCREEN,
          window.WindowStatusType.MAXIMIZE, window.WindowStatusType.FLOATING].includes(main.getWindowStatus())) {
          throw new Error('Cannot resize a window whose original mode cannot be restored');
        }
        this.rememberOriginal(main, ability.context.config.fontSizeScale ?? 1, snapshotPath);
        application.setFontSizeScale(command.fontScale);
        telemetry.requestedFontScale = command.fontScale;
        if (command.widthVp > 0) {
          telemetry.requestedWidthVp = command.widthVp;
          try {
            if (main.getWindowStatus() !== window.WindowStatusType.FLOATING) { await main.recover(); }
            const original: QaUiWindowSnapshot = JSON.parse(fs.readTextSync(snapshotPath));
            original.windowChanged = true;
            this.write(snapshotPath, JSON.stringify(original));
            await main.resizeAsync(Math.round(context.vp2px(command.widthVp)),
              command.heightVp > 0 ? Math.round(context.vp2px(command.heightVp)) : main.getWindowProperties().windowRect.height);
          } catch (error) { telemetry.resizeError = String(error); }
        }
      } else if (command.operation === 'ui-restore') {
        if (fs.accessSync(snapshotPath)) {
          const original: QaUiWindowSnapshot = JSON.parse(fs.readTextSync(snapshotPath));
          application.setFontSizeScale(original.fontScale);
          if (original.windowChanged && !(main.getWindowStatus() === original.status && this.sameRect(main, original))) {
            if (original.status === window.WindowStatusType.FLOATING) {
              if (main.getWindowStatus() !== window.WindowStatusType.FLOATING) { await main.recover(); }
              await main.resizeAsync(original.width, original.height);
              await main.moveWindowTo(original.left, original.top);
            } else if (original.status === window.WindowStatusType.FULL_SCREEN) {
              await main.maximize(window.MaximizePresentation.ENTER_IMMERSIVE);
            } else if (original.status === window.WindowStatusType.MAXIMIZE) {
              await main.maximize(window.MaximizePresentation.EXIT_IMMERSIVE);
            } else { throw new Error('Refusing to replace an unsupported original window mode'); }
            let restored: boolean = false;
            for (let attempt: number = 0; attempt < 20; attempt++) {
              if (main.getWindowStatus() === original.status
                && (original.status !== window.WindowStatusType.FLOATING || this.sameRect(main, original))) {
                restored = true; break;
              }
              await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 250); });
            }
            if (!restored) {
              throw new Error('Window mode was not restored; original snapshot retained');
            }
          }
          fs.unlinkSync(snapshotPath);
        }
      } else if (command.operation === 'ui-open') {
        if (!['pages/Viewer', 'pages/ImageEditor'].includes(command.page)
          || !/^perfqa-[a-zA-Z0-9-]+-ui-\d+$/.test(command.assetId)
          || command.ids.some((id: string): boolean => !/^perfqa-[a-zA-Z0-9-]+-ui-\d+$/.test(id))) {
          throw new Error('Only owned UI fixtures can be opened by the test runner');
        }
        const requestedFont: number = command.fontScale ?? 0;
        if (requestedFont !== 0) {
          if (![1, 1.3, 2].includes(requestedFont)) { throw new Error('Use fontScale 1/1.3/2'); }
          this.rememberOriginal(main, ability.context.config.fontSizeScale ?? 1, snapshotPath);
          application.setFontSizeScale(requestedFont);
          telemetry.requestedFontScale = requestedFont;
          await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 700); });
        }
        const params: ViewerRequest = { id: command.assetId, ids: command.ids, rename: true };
        await context.getRouter().pushUrl({ url: command.page, params: params });
      } else if (command.operation !== 'ui-inspect') { throw new Error('Unknown UI window operation'); }
      await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 700); });
      const properties: window.WindowProperties = main.getWindowProperties();
      const rect: window.Rect = properties.windowRect;
      telemetry.layoutFullScreen = properties.isLayoutFullScreen;
      telemetry.widthVp = context.px2vp(rect.width); telemetry.heightVp = context.px2vp(rect.height);
      if (telemetry.requestedWidthVp > 0 && Math.abs(telemetry.widthVp - telemetry.requestedWidthVp) > 0.5
        && telemetry.resizeError.length === 0) {
        telemetry.resizeError = 'System did not apply requested width; inspect actual widthVp instead';
      }
      telemetry.pxPerVp = context.vp2px(1);
      telemetry.fontScale = ability.context.config.fontSizeScale ?? 1;
      telemetry.maxFontScale = context.getMaxFontScale();
      telemetry.followsSystemFont = context.isFollowingSystemFontScale();
      telemetry.status = main.getWindowStatus();
      try { telemetry.limits = main.getWindowLimitsVP(); } catch (error) { /* Unsupported devices still report actual geometry. */ }
      return JSON.stringify(telemetry);
    } catch (error) {
      console.error('UiWindowControl.execute failed');
      throw error as Error;
    }
  }
}
