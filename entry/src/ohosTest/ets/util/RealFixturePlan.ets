import { DownloadItem } from '../../../main/ets/model/Models';

/** Pure ownership boundary for append/remove-only real-device fixtures. */
export class QaRealFixturePlan {
  static prefix(run: string): string {
    if (!/^[a-zA-Z0-9-]{1,40}$/.test(run)) { throw new Error('Invalid QA run'); }
    return 'perfqa-' + run + '-';
  }

  static merge(current: DownloadItem[], added: DownloadItem[], run: string, folder: string): DownloadItem[] {
    const prefix: string = QaRealFixturePlan.prefix(run);
    const seen: Set<string> = new Set<string>();
    for (const item of current) {
      if (seen.has(item.id) || item.id.startsWith(prefix)) { throw new Error('Existing or duplicate QA IDs'); }
      seen.add(item.id);
    }
    for (const item of added) {
      if (!item.id.startsWith(prefix) || !item.path.startsWith(folder + '/') || seen.has(item.id)) {
        throw new Error('Fixture ownership mismatch');
      }
      seen.add(item.id);
    }
    return added.concat(current);
  }

  static remove(current: DownloadItem[], ids: string[], run: string, folder: string): DownloadItem[] {
    const prefix: string = QaRealFixturePlan.prefix(run);
    const owned: Set<string> = new Set<string>();
    for (const id of ids) {
      if (!id.startsWith(prefix) || owned.has(id)) { throw new Error('Invalid fixture manifest'); }
      owned.add(id);
    }
    for (const item of current) {
      if (item.id.startsWith(prefix) && !owned.has(item.id)) { throw new Error('Unexpected QA record'); }
      if (owned.has(item.id) && !item.path.startsWith(folder + '/')) { throw new Error('QA path changed'); }
    }
    return current.filter((item: DownloadItem): boolean => !owned.has(item.id));
  }
}
