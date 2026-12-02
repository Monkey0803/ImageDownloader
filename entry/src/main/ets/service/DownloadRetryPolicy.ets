import { DownloadItem, failureKindOf } from '../model/Models';

/** Pure retry decisions; native cancellation, file cleanup and queue pumping stay in the store. */
export class DownloadRetryPolicy {
  static automatic(item: DownloadItem): boolean {
    return item.status !== 'completed' && item.status !== 'cancelled'
      && failureKindOf(item.error) === 'network' && item.attempts === 0 && item.batchId.length === 0;
  }

  static reset(item: DownloadItem): void {
    item.status = 'queued'; item.error = ''; item.processed = 0; item.total = 0; item.taskId = '';
    item.waitReason = ''; item.recoveryMessage = ''; item.speedBps = 0; item.etaSeconds = 0;
  }

  static prepare(item: DownloadItem): boolean {
    if (item.status !== 'failed' && item.status !== 'cancelled') { return false; }
    DownloadRetryPolicy.reset(item);
    return true;
  }
}
