import { DownloadItem, PictureItem } from '../model/Models';

export type DownloadPresence = 'new' | 'active' | 'completed';

export class AdmissionResult {
  added: number = 0;
  skippedActive: number = 0;
  skippedCompleted: number = 0;
  skippedRepeated: number = 0;

  skipped(): number { return this.skippedActive + this.skippedCompleted + this.skippedRepeated; }
}

export class AdmissionPlan {
  items: PictureItem[] = [];
  result: AdmissionResult = new AdmissionResult();
}

/** Source index shared by admission checks and discovery badges; paths are checked only on lookup. */
export class DownloadPresenceIndex {
  private sources: Map<string, DownloadItem[]> = new Map<string, DownloadItem[]>();

  constructor(downloads: DownloadItem[]) {
    for (const item of downloads) {
      if (item.origin === 'edited') { continue; }
      const key: string = item.kind + '\u0000' + item.url;
      const records: DownloadItem[] = this.sources.get(key) ?? [];
      records.push(item);
      this.sources.set(key, records);
    }
  }

  presence(url: string, kind: string, exists: (path: string) => boolean): DownloadPresence {
    let completed: boolean = false;
    for (const item of this.sources.get(kind + '\u0000' + url) ?? []) {
      if (['queued', 'waiting', 'running', 'paused', 'starting'].includes(item.status)) { return 'active'; }
      if (item.status === 'completed' && item.path.length > 0 && exists(item.path)) { completed = true; }
    }
    return completed ? 'completed' : 'new';
  }
}

/** One URL and media kind identify a source. Query parameters remain part of the URL. */
export class DownloadAdmission {
  static presence(url: string, kind: string, downloads: DownloadItem[], exists: (path: string) => boolean): DownloadPresence {
    return new DownloadPresenceIndex(downloads).presence(url, kind, exists);
  }

  static plan(pictures: PictureItem[], downloads: DownloadItem[], exists: (path: string) => boolean,
    allowCompleted: boolean = false): AdmissionPlan {
    const plan: AdmissionPlan = new AdmissionPlan();
    const seen: Set<string> = new Set<string>();
    const sources: DownloadPresenceIndex = new DownloadPresenceIndex(downloads);
    for (const picture of pictures) {
      if (!picture.selected || picture.url.length === 0) { continue; }
      const key: string = picture.kind + '\u0000' + picture.url;
      if (seen.has(key)) { plan.result.skippedRepeated++; continue; }
      seen.add(key);
      const state: DownloadPresence = sources.presence(picture.url, picture.kind, exists);
      if (state === 'active') { plan.result.skippedActive++; continue; }
      if (state === 'completed' && !allowCompleted) { plan.result.skippedCompleted++; continue; }
      plan.items.push(picture);
    }
    plan.result.added = plan.items.length;
    return plan;
  }
}
