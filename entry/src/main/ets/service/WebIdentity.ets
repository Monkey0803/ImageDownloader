import { webview } from '@kit.ArkWeb';
import { BROWSER_USER_AGENTS } from '../model/SettingsOptions';

/**
 * Request identity shared by downloads, previews and HEAD probes.
 *
 * Some image CDNs (Coolapk's `image.coolapk.com` is one) answer non-browser clients with an
 * HTML anti-bot challenge (HTTP 567) instead of the image. Sending the same User-Agent the
 * embedded browser uses keeps those requests on the normal image path. The value is cached
 * for the process; the constant is only a fallback for devices without the Web capability.
 */
export class WebIdentity {
  static readonly FALLBACK_USER_AGENT: string =
    'Mozilla/5.0 (Phone; OpenHarmony 6.1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36 ArkWeb/4.1.6.1 Mobile';
  private static cachedUserAgent: string = '';
  private static mode: string = 'system';
  private static readonly ANDROID_USER_AGENT: string =
    'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Mobile Safari/537.36';
  private static readonly DESKTOP_USER_AGENT: string =
    'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36';
  private static readonly WINDOWS_USER_AGENT: string =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36';
  private static readonly MACOS_USER_AGENT: string =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36';
  private static readonly IPHONE_USER_AGENT: string =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';
  private static readonly IPAD_USER_AGENT: string =
    'Mozilla/5.0 (iPad; CPU OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

  static setMode(mode: string): void {
    WebIdentity.mode = BROWSER_USER_AGENTS.option(mode).id;
    WebIdentity.cachedUserAgent = '';
  }

  static selectedUserAgent(): string {
    if (WebIdentity.mode === 'android') { return WebIdentity.ANDROID_USER_AGENT; }
    if (WebIdentity.mode === 'desktop') { return WebIdentity.DESKTOP_USER_AGENT; }
    if (WebIdentity.mode === 'windows') { return WebIdentity.WINDOWS_USER_AGENT; }
    if (WebIdentity.mode === 'macos') { return WebIdentity.MACOS_USER_AGENT; }
    if (WebIdentity.mode === 'iphone') { return WebIdentity.IPHONE_USER_AGENT; }
    if (WebIdentity.mode === 'ipad') { return WebIdentity.IPAD_USER_AGENT; }
    return WebIdentity.userAgent();
  }

  static userAgent(): string {
    if (WebIdentity.mode !== 'system') { return WebIdentity.selectedUserAgent(); }
    if (WebIdentity.cachedUserAgent.length > 0) {
      return WebIdentity.cachedUserAgent;
    }
    try {
      const agent: string = webview.WebviewController.getDefaultUserAgent();
      if (agent.length > 0) {
        WebIdentity.cachedUserAgent = agent;
        return agent;
      }
    } catch (error) {}
    WebIdentity.cachedUserAgent = WebIdentity.FALLBACK_USER_AGENT;
    return WebIdentity.cachedUserAgent;
  }
}
