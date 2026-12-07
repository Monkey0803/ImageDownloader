/**
 * 一个需要登录的站点记录。
 *
 * 只保存 origin / host 与用户偏好，不保存 Cookie、页面标题或任何账号信息：
 * 登录凭据始终留在 ArkWeb 自己的 Cookie / WebStorage 中。
 */
@ObservedV2
export class SiteLoginRecord {
  @Trace origin: string = '';
  @Trace host: string = '';
  /** true = 关闭应用后仍保留登录；false = 仅本次会话。 */
  @Trace keep: boolean = true;
  @Trace lastUsedAt: number = 0;
}

/** 显式线格式：@Trace 字段不能直接 JSON.stringify，写盘前必须先转成这个普通 DTO。 */
export class SiteLoginDto {
  origin: string = '';
  host: string = '';
  keep: boolean = true;
  lastUsedAt: number = 0;
}
