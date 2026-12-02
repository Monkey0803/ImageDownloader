import { DownloadItem } from '../model/Models';

/** 一次读取的文件快照：图库占位与预览源使用同一套可用性规则。 */
export class DownloadAvailability {
  original: boolean = false;
  stillPath: string = '';
  motionPath: string = '';
  missing: boolean = false;
  recovering: boolean = false;

  static read(item: DownloadItem, exists: (path: string) => boolean,
    includeComponents: boolean = true): DownloadAvailability {
    const result: DownloadAvailability = new DownloadAvailability();
    const present: boolean = (item.status === 'completed' || item.missingRecovery)
      && item.path.length > 0 && exists(item.path);
    result.original = item.status === 'completed' && present;
    result.missing = item.status === 'completed' && !present;
    result.recovering = item.missingRecovery && !present;
    if (includeComponents && item.kind === 'livephoto') {
      if (item.stillPath.length > 0 && exists(item.stillPath)) { result.stillPath = item.stillPath; }
      if (item.motionPath.length > 0 && exists(item.motionPath)) { result.motionPath = item.motionPath; }
    }
    return result;
  }

  signature(): string {
    return this.original.toString() + '|' + this.stillPath + '|' + this.motionPath;
  }
}

class DownloadAvailabilityEntry {
  fingerprint: string = '';
  available: DownloadAvailability = new DownloadAvailability();
}

/** 进度通知复用快照；路径/状态变化重读单项，页面显式刷新时强制重新检查。 */
export class DownloadAvailabilityCache {
  private entries: Map<string, DownloadAvailabilityEntry> = new Map<string, DownloadAvailabilityEntry>();
  private includeComponents: boolean;

  constructor(includeComponents: boolean = true) { this.includeComponents = includeComponents; }

  invalidate(id: string): void { this.entries.delete(id); }

  read(item: DownloadItem, exists: (path: string) => boolean,
    force: boolean = false): DownloadAvailability {
    // 只序列化显式字段数组，不能 stringify 可观察模型本身。
    const fingerprint: string = JSON.stringify([item.status, item.path, item.kind, item.stillPath,
      item.motionPath, item.missingRecovery.toString()]);
    let entry: DownloadAvailabilityEntry | undefined = this.entries.get(item.id);
    if (force || entry === undefined || entry.fingerprint !== fingerprint) {
      entry = new DownloadAvailabilityEntry();
      entry.fingerprint = fingerprint;
      entry.available = DownloadAvailability.read(item, exists, this.includeComponents);
    }
    this.entries.set(item.id, entry);
    return entry.available;
  }

  refresh(items: DownloadItem[], exists: (path: string) => boolean,
    force: boolean = false): Map<string, DownloadAvailability> {
    const next: Map<string, DownloadAvailabilityEntry> = new Map<string, DownloadAvailabilityEntry>();
    const result: Map<string, DownloadAvailability> = new Map<string, DownloadAvailability>();
    for (const item of items) {
      const available: DownloadAvailability = this.read(item, exists, force);
      const entry: DownloadAvailabilityEntry = this.entries.get(item.id) ?? new DownloadAvailabilityEntry();
      next.set(item.id, entry);
      result.set(item.id, available);
    }
    this.entries = next;
    return result;
  }
}
