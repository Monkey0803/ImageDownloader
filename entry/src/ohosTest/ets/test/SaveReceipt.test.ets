import { describe, it, expect } from '@ohos/hypium';
import { BatchItem, DownloadItem, SavedState, ZipItem } from '../../../main/ets/model/Models';
import { ReceiptWire } from '../../../main/ets/model/SaveReceipt';
import { StoreState } from '../../../main/ets/service/StoreState';

export default function saveReceiptTest() {
  describe('SaveReceipt', () => {
    it('preserves_queued_download_and_batch_targets_across_restart', 0, () => {
      const state: SavedState = new SavedState();
      const download: DownloadItem = new DownloadItem();
      download.receipt.target = 'custom';
      download.receipt.folderUri = 'file://docs/A';
      download.receipt.status = 'queued';
      const batch: BatchItem = new BatchItem();
      batch.receipt.target = 'custom';
      batch.receipt.folderUri = 'file://docs/A';
      batch.receipt.status = 'queued';
      state.downloads = [download]; state.batches = [batch];
      state.downloadLocation = 'custom'; state.customDirUri = 'file://docs/B';
      const raw: string = StoreState.serialize(state);
      expect(raw.includes('__ob_')).assertFalse();
      const safe: SavedState = StoreState.normalized(StoreState.parse(raw) ?? new SavedState());
      expect(safe.downloads[0].receipt.folderUri).assertEqual('file://docs/A');
      expect(safe.downloads[0].receipt.status).assertEqual('queued');
      expect(safe.batches[0].receipt.folderUri).assertEqual('file://docs/A');
      expect(safe.batches[0].receipt.status).assertEqual('queued');
      expect(safe.customDirUri).assertEqual('file://docs/B');
    });

    it('restores_unstarted_external_save_after_original_completed_as_retryable', 0, () => {
      const wire: ReceiptWire = new ReceiptWire();
      wire.target = 'custom'; wire.folderUri = 'file://docs/A'; wire.status = 'queued';
      expect(ReceiptWire.restore(wire, true).status).assertEqual('interrupted');
      expect(ReceiptWire.restore(wire, true).folderUri).assertEqual('file://docs/A');
      expect(ReceiptWire.restore(wire).status).assertEqual('queued');
      wire.target = 'app';
      expect(ReceiptWire.restore(wire, true).status).assertEqual('local');
    });

    it('old_records_do_not_claim_an_unverified_external_copy', 0, () => {
      const receipt = ReceiptWire.restore(undefined);
      expect(receipt.status).assertEqual('');
      expect(receipt.message).assertEqual('');
    });

    it('round_trips_download_and_archive_receipts_without_proxy_names', 0, () => {
      const state: SavedState = new SavedState();
      const item: DownloadItem = new DownloadItem();
      item.id = 'image';
      item.status = 'completed';
      item.receipt.target = 'gallery';
      item.receipt.status = 'saved';
      item.receipt.parts = ['image'];
      item.receipt.message = '已另存到系统相册';
      item.recoveryMessage = '本次从头重新下载';
      state.downloads = [item];
      const zip: ZipItem = new ZipItem();
      zip.receipt.target = 'custom';
      zip.receipt.folderUri = 'file://docs/folder';
      zip.receipt.status = 'failed';
      state.zips = [zip];
      const raw: string = StoreState.serialize(state);
      expect(raw.includes('__ob_')).assertFalse();
      const safe: SavedState = StoreState.normalized(StoreState.parse(raw) ?? new SavedState());
      expect(safe.downloads[0].receipt.status).assertEqual('saved');
      expect(safe.downloads[0].receipt.parts.join(',')).assertEqual('image');
      expect(safe.downloads[0].recoveryMessage).assertEqual('本次从头重新下载');
      expect(safe.zips[0].receipt.folderUri).assertEqual('file://docs/folder');
    });

    it('marks_interrupted_confirmation_without_forgetting_successful_parts', 0, () => {
      const pending: ReceiptWire = new ReceiptWire();
      pending.target = 'gallery';
      pending.status = 'pending';
      pending.parts = ['still'];
      const restored = ReceiptWire.restore(pending);
      expect(restored.status).assertEqual('interrupted');
      expect(restored.parts.join(',')).assertEqual('still');
      expect(restored.message.includes('未确认')).assertTrue();
    });
  });
}
