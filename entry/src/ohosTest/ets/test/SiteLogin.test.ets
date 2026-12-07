import { describe, expect, it } from '@ohos/hypium';
import { SiteLoginDto, SiteLoginRecord } from '../../../main/ets/model/SiteLogin';
import { SiteSession } from '../../../main/ets/service/SiteSession';
import { ScanProtocol } from '../../../main/ets/service/PageScanner';
import { DownloadStore } from '../../../main/ets/service/DownloadStore';

export default function siteLoginTest() {
  describe('SiteSession', () => {
    it('parses_origin_and_host', 0, () => {
      expect(SiteSession.originOf('https://Example.COM/a?x=1')).assertEqual('https://example.com');
      expect(SiteSession.hostOf('http://127.0.0.1:8080/page')).assertEqual('127.0.0.1:8080');
      expect(SiteSession.originOf('about:blank')).assertEqual('');
      expect(SiteSession.originOf('')).assertEqual('');
    });

    it('dedupes_by_origin_and_updates_recent_time', 0, () => {
      let records: SiteLoginRecord[] = [];
      records = SiteSession.rememberIn(records, 'https://a.test/one', 1);
      records = SiteSession.rememberIn(records, 'https://b.test/two', 2);
      records = SiteSession.rememberIn(records, 'https://a.test/three', 3);
      expect(records.length).assertEqual(2);
      expect(records[0].origin).assertEqual('https://a.test');
      expect(records[0].lastUsedAt).assertEqual(3);
      expect(records[0].keep).assertTrue();
      expect(records[1].origin).assertEqual('https://b.test');
    });

    it('caps_records_at_twenty', 0, () => {
      let records: SiteLoginRecord[] = [];
      for (let index: number = 0; index < 25; index++) {
        records = SiteSession.rememberIn(records, 'https://site' + index.toString() + '.test/a', index);
      }
      expect(records.length).assertEqual(20);
      expect(records[0].origin).assertEqual('https://site24.test');
    });

    it('normalizes_bad_and_duplicate_records', 0, () => {
      const raw: SiteLoginDto[] = [];
      const valid: SiteLoginDto = new SiteLoginDto();
      valid.origin = 'HTTPS://Example.com/path';
      valid.lastUsedAt = 5;
      raw.push(valid);
      const duplicate: SiteLoginDto = new SiteLoginDto();
      duplicate.origin = 'https://example.com/other';
      duplicate.keep = false;
      raw.push(duplicate);
      const invalid: SiteLoginDto = new SiteLoginDto();
      invalid.origin = 'javascript:alert(1)';
      raw.push(invalid);
      const records: SiteLoginRecord[] = SiteSession.normalize(raw);
      expect(records.length).assertEqual(1);
      expect(records[0].origin).assertEqual('https://example.com');
      expect(records[0].host).assertEqual('example.com');
      expect(records[0].keep).assertTrue();
    });

    it('parses_login_wall_flag', 0, () => {
      const wall: string = '{"title":"登录","url":"https://example.com/login","images":[],"loginWall":true}';
      expect(ScanProtocol.parse(wall).loginWall).assertTrue();
      const normal: string = '{"title":"图库","url":"https://example.com/gallery","images":[]}';
      expect(ScanProtocol.parse(normal).loginWall).assertFalse();
    });

    it('classifies_html_response_as_login_hint', 0, () => {
      expect(DownloadStore.responseError(200, 'text/html; charset=utf-8', 'image'))
        .assertEqual('服务器返回网页，可能需要登录或防盗链');
      expect(DownloadStore.responseError(200, 'application/json', 'image'))
        .assertEqual('服务器返回网页，可能需要登录或防盗链');
      expect(DownloadStore.responseError(200, 'image/png', 'image')).assertEqual('');
    });
  });
}
