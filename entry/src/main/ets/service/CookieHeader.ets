import { webview } from '@kit.ArkWeb';

/**
 * Cookie 头的最小读取实现。
 *
 * 只依赖 ArkWeb，不碰文件系统；`SiteSession` 负责站点记录与清理，页面扫描链路
 * （例如微博正文接口）可以只引用这个轻量入口，避免把文件能力带进纯网页模块。
 */
export class CookieHeader {
  static forUrl(url: string): string {
    try {
      return webview.WebCookieManager.fetchCookieSync(url, false, true);
    } catch (error) {
      return '';
    }
  }
}
