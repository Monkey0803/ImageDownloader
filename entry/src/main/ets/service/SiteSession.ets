import { fileIo as fs } from '@kit.CoreFileKit';
import { webview } from '@kit.ArkWeb';
import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { SiteLoginDto, SiteLoginRecord } from '../model/SiteLogin';
import { CookieHeader } from './CookieHeader';

/**
 * 站点登录会话的唯一入口。
 *
 * - 所有 Cookie 读取都走 `cookieFor()`，避免下载 / 预览 / 缩略图 / HEAD 探测各写一份；
 * - 站点记录只保存 origin / host 与「保持登录」偏好，不保存凭据；
 * - 系统没有按 URL 删除 Cookie 的 API，因此「退出该站登录」是 best-effort：
 *   把该 URL 可见的 Cookie 名逐个置为过期，再清掉该 origin 的 WebStorage；
 *   设置页另有「清除全部网站登录」作为兜底。
 */
export class SiteSession {
  private static readonly LIMIT: number = 20;
  private static readonly FILE_NAME: string = '/site-logins.json';
  private static filesDir: string = '';
  private static records: SiteLoginRecord[] = [];
  private static readonly X_ASSET: string = 'imagedownloader.x.session.v1';
  private static readonly X_COOKIE_NAMES: string[] = ['auth_token', 'ct0', 'twid', 'kdt'];

  static initialize(filesDir: string): void {
    SiteSession.filesDir = filesDir;
    SiteSession.records = SiteSession.load();
  }

  /** 只从 URL 里取 `https://host[:port]`，非法地址返回空串。 */
  static originOf(url: string): string {
    const match: RegExpExecArray | null = /^(https?):\/\/([^\/?#]+)/i.exec((url || '').trim());
    if (match === null) { return ''; }
    return match[1].toLowerCase() + '://' + match[2].toLowerCase();
  }

  static hostOf(url: string): string {
    const origin: string = SiteSession.originOf(url);
    const at: number = origin.indexOf('://');
    return at < 0 ? '' : origin.substring(at + 3);
  }

  /**
   * Cookie 的统一读取入口。
   *
   * 第三个参数会带上第一方分区 Cookie（API 26+），部分登录站点的图片在分区环境里；
   * 读取失败按「没有 Cookie」处理，绝不把异常抛给下载或预览。
   */
  static cookieFor(url: string): string {
    return CookieHeader.forUrl(url);
  }

  static list(): SiteLoginRecord[] {
    return SiteSession.records.slice();
  }

  /** 记录一个需要登录的来源站点；同一 origin 只保留一条。 */
  static remember(url: string, at: number): void {
    const origin: string = SiteSession.originOf(url);
    if (origin.length === 0) { return; }
    const existing: SiteLoginRecord | undefined = SiteSession.records.find(
      (item: SiteLoginRecord): boolean => item.origin === origin);
    SiteSession.records = SiteSession.rememberIn(SiteSession.records, url, at);
    // 已存在的站点只更新内存里的最近访问时间，避免批量失败时每个任务都写一次盘。
    if (existing === undefined) { SiteSession.save(); }
  }

  /**
   * 已登录页可能不会再出现登录墙，因此用明确的认证 Cookie 补建站点记录。
   * 只检查常见认证 Cookie 名称，不把普通分析 / 偏好 Cookie 当成登录状态。
   */
  static rememberAuthenticated(url: string, at: number): void {
    const origin: string = SiteSession.originOf(url);
    if (origin.length === 0) { return; }
    if (!SiteSession.hasAuthenticatedCookie(url)) {
      if (SiteSession.hostOf(url) === 'x.com') { SiteSession.removeXSession(); }
      return;
    }
    SiteSession.remember(url, at);
    if (SiteSession.hostOf(url) === 'x.com') { SiteSession.backupXSession(); }
  }

  /** Presence check only; this does not guarantee the remote site still accepts the token. */
  static hasAuthenticatedCookie(url: string): boolean {
    const header: string = SiteSession.cookieFor(url);
    return /(?:^|;\s*)(?:auth_token|sessionid|c_user|sub|subp|sessdata|li_at|reddit_session|sapisid|__secure-1psid)=/i.test(header);
  }

  /** 纯合并逻辑，宿主测试可直接调用，不触碰 Cookie 与磁盘。 */
  static rememberIn(records: SiteLoginRecord[], url: string, at: number): SiteLoginRecord[] {
    const origin: string = SiteSession.originOf(url);
    if (origin.length === 0) { return records; }
    const host: string = SiteSession.hostOf(url);
    const existing: SiteLoginRecord | undefined = records.find(
      (item: SiteLoginRecord): boolean => item.origin === origin);
    if (existing !== undefined) {
      existing.host = host;
      existing.lastUsedAt = at;
      return records.slice().sort(SiteSession.newestFirst).slice(0, SiteSession.LIMIT);
    }
    const record: SiteLoginRecord = new SiteLoginRecord();
    record.origin = origin;
    record.host = host;
    record.keep = true;
    record.lastUsedAt = at;
    return [record, ...records].sort(SiteSession.newestFirst).slice(0, SiteSession.LIMIT);
  }

  /** 坏数据 / 旧数据归一：丢弃非 http(s) origin，补默认 keep=true，去重并限长。 */
  static normalize(raw: SiteLoginDto[]): SiteLoginRecord[] {
    const records: SiteLoginRecord[] = [];
    if (!Array.isArray(raw)) { return records; }
    for (const item of raw) {
      if (item === null || item === undefined || typeof item.origin !== 'string') { continue; }
      const origin: string = SiteSession.originOf(item.origin);
      if (origin.length === 0) { continue; }
      if (records.some((record: SiteLoginRecord): boolean => record.origin === origin)) { continue; }
      const record: SiteLoginRecord = new SiteLoginRecord();
      record.origin = origin;
      record.host = SiteSession.hostOf(origin);
      record.keep = typeof item.keep === 'boolean' ? item.keep : true;
      record.lastUsedAt = typeof item.lastUsedAt === 'number' && Number.isFinite(item.lastUsedAt)
        && item.lastUsedAt > 0 ? item.lastUsedAt : 0;
      records.push(record);
    }
    return records.sort(SiteSession.newestFirst).slice(0, SiteSession.LIMIT);
  }

  /** 只导出显式 DTO，避免 @Trace 代理字段写出 `__ob_` 前缀。 */
  static serialize(records: SiteLoginRecord[]): SiteLoginDto[] {
    const out: SiteLoginDto[] = [];
    for (const record of records) {
      const item: SiteLoginDto = new SiteLoginDto();
      item.origin = record.origin;
      item.host = record.host;
      item.keep = record.keep;
      item.lastUsedAt = record.lastUsedAt;
      out.push(item);
    }
    return out;
  }

  /** 关闭「保持登录」会立即退出该站登录；保留记录，方便用户再次开启。 */
  static setKeep(origin: string, keep: boolean): boolean {
    const record: SiteLoginRecord | undefined = SiteSession.records.find(
      (item: SiteLoginRecord): boolean => item.origin === origin);
    if (record === undefined) { return false; }
    record.keep = keep;
    if (!keep) { SiteSession.clearSiteData(origin); }
    SiteSession.save();
    return true;
  }

  static clearSite(origin: string): boolean {
    const record: SiteLoginRecord | undefined = SiteSession.records.find(
      (item: SiteLoginRecord): boolean => item.origin === origin);
    if (record === undefined) { return false; }
    record.keep = false;
    SiteSession.clearSiteData(origin);
    SiteSession.save();
    return true;
  }

  static clearAll(): boolean {
    let ok: boolean = true;
    try {
      webview.WebCookieManager.clearAllCookiesSync();
    } catch (error) {
      ok = false;
    }
    try {
      webview.WebStorage.deleteAllData();
    } catch (error) {
      ok = false;
    }
    SiteSession.records = [];
    SiteSession.removeXSession();
    SiteSession.save();
    return ok;
  }

  /**
   * 应用启动时清理「仅本次会话」站点。
   *
   * 只处理 keep=false 的记录；Cookie 清理不依赖 Web 组件。WebStorage 在 Web 尚未加载时
   * 可能失败，失败就留给下次启动或用户手动清除，不影响应用启动。
   */
  static sweepTransient(): void {
    for (const record of SiteSession.records) {
      if (!record.keep) { SiteSession.clearSiteData(record.origin); }
    }
  }

  /** 将当前登录态同步写入磁盘，避免应用退出早于异步保存完成。 */
  static flushCookies(): boolean {
    try {
      SiteSession.backupXSession();
      webview.WebCookieManager.saveCookieSync();
      return true;
    } catch (error) {
      return false;
    }
  }

  private static newestFirst(left: SiteLoginRecord, right: SiteLoginRecord): number {
    return right.lastUsedAt - left.lastUsedAt;
  }

  private static clearSiteData(origin: string): void {
    if (SiteSession.hostOf(origin) === 'x.com') { SiteSession.removeXSession(); }
    SiteSession.expireCookies(origin);
    SiteSession.clearStorage(origin);
    SiteSession.flushCookies();
  }

  /** ArkWeb on some form factors drops session cookies on process exit. Keep only X login cookies in Asset Store. */
  static restoreXSession(): void {
    const record: SiteLoginRecord | undefined = SiteSession.records.find((item: SiteLoginRecord): boolean =>
      item.host === 'x.com' && item.keep);
    if (record === undefined || SiteSession.hasAuthenticatedCookie('https://x.com/')) { return; }
    try {
      const query: asset.AssetMap = SiteSession.xAssetQuery();
      query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const rows: asset.AssetMap[] = asset.querySync(query);
      const secret: Uint8Array | undefined = rows[0]?.get(asset.Tag.SECRET) as Uint8Array | undefined;
      if (secret === undefined) { return; }
      const saved: string = new util.TextDecoder().decodeToString(secret);
      const data: string[] = JSON.parse(saved) as string[];
      if (!Array.isArray(data)) { return; }
      for (const pair of data) {
        const at: number = pair.indexOf('=');
        const name: string = pair.substring(0, at);
        if (at < 1 || !SiteSession.X_COOKIE_NAMES.includes(name)) { continue; }
        const flags: string = name === 'auth_token' || name === 'kdt' ? '; HttpOnly' : '';
        webview.WebCookieManager.configCookieSync('https://x.com/', pair + '; Path=/; Secure' + flags, false, true);
      }
      webview.WebCookieManager.saveCookieSync();
    } catch (error) {
      // Missing or unavailable Asset Store data must not prevent the browser from opening.
    }
  }

  private static backupXSession(): void {
    if (!SiteSession.records.some((item: SiteLoginRecord): boolean => item.host === 'x.com' && item.keep)) { return; }
    const header: string = SiteSession.cookieFor('https://x.com/');
    if (!/(?:^|;\s*)auth_token=/.test(header)) { return; }
    const pairs: string[] = header.split(';').map((part: string): string => part.trim())
      .filter((part: string): boolean => SiteSession.X_COOKIE_NAMES.includes(part.substring(0, part.indexOf('='))));
    const encoded: Uint8Array = new util.TextEncoder().encodeInto(JSON.stringify(pairs));
    if (encoded.length >= 1024) { return; }
    try {
      const update: asset.AssetMap = new Map();
      update.set(asset.Tag.SECRET, encoded);
      asset.updateSync(SiteSession.xAssetQuery(), update);
    } catch (error) {
      try {
        const entry: asset.AssetMap = SiteSession.xAssetQuery();
        entry.set(asset.Tag.SECRET, encoded);
        entry.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
        asset.addSync(entry);
      } catch (ignored) {}
    }
  }

  private static xAssetQuery(): asset.AssetMap {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, new util.TextEncoder().encodeInto(SiteSession.X_ASSET));
    return query;
  }

  private static removeXSession(): void {
    try { asset.removeSync(SiteSession.xAssetQuery()); } catch (error) {}
  }

  private static expireCookies(origin: string): void {
    const url: string = origin + '/';
    const header: string = SiteSession.cookieFor(url);
    if (header.length === 0) { return; }
    const host: string = SiteSession.hostOf(url);
    const dot: number = host.indexOf('.');
    const parent: string = dot > 0 ? host.substring(dot + 1) : '';
    for (const part of header.split(';')) {
      const exactly: number = part.indexOf('=');
      const name: string = (exactly < 0 ? part : part.substring(0, exactly)).trim();
      if (name.length === 0) { continue; }
      SiteSession.expireCookie(url, name, '');
      SiteSession.expireCookie(url, name, '; Domain=' + host);
      if (parent.length > 0) { SiteSession.expireCookie(url, name, '; Domain=.' + parent); }
    }
  }

  private static expireCookie(url: string, name: string, suffix: string): void {
    try {
      webview.WebCookieManager.configCookieSync(url,
        name + '=; Max-Age=0; Path=/' + suffix, false, true);
    } catch (error) {}
  }

  private static clearStorage(origin: string): void {
    try {
      webview.WebStorage.getOrigins().then((origins: webview.WebStorageOrigin[]): void => {
        for (const item of origins) {
          if (item.origin === origin || item.origin === origin + '/') {
            try { webview.WebStorage.deleteOrigin(item.origin); } catch (error) {}
          }
        }
      }).catch((): void => {});
    } catch (error) {}
  }

  private static load(): SiteLoginRecord[] {
    if (SiteSession.filesDir.length === 0) { return []; }
    try {
      const path: string = SiteSession.filesDir + SiteSession.FILE_NAME;
      if (!fs.accessSync(path)) { return []; }
      return SiteSession.normalize(JSON.parse(fs.readTextSync(path)) as SiteLoginDto[]);
    } catch (error) {
      return [];
    }
  }

  private static save(): void {
    if (SiteSession.filesDir.length === 0) { return; }
    const path: string = SiteSession.filesDir + SiteSession.FILE_NAME;
    const temp: string = path + '.tmp';
    try {
      const file: fs.File = fs.openSync(temp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, JSON.stringify(SiteSession.serialize(SiteSession.records)));
      } finally {
        fs.closeSync(file);
      }
      fs.renameSync(temp, path);
    } catch (error) {
      // 站点列表只是辅助信息，写盘失败不能影响下载与登录。
    }
  }
}
