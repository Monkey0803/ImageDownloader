export interface ReceiptData {
  target: string;
  folderUri: string;
  status: string;
  message: string;
  parts: string[];
}

/** queued 是入队时固定的保存计划；pending 才是另存已启动，重启不自动重复弹系统保存框。 */
@ObservedV2
export class SaveReceipt implements ReceiptData {
  @Trace target: string = '';
  @Trace folderUri: string = '';
  @Trace status: string = '';
  @Trace message: string = '';
  /** 实况照片以 still / motion 分别记录，重试只保存未成功的部分。 */
  @Trace parts: string[] = [];
}

export class ReceiptWire implements ReceiptData {
  target: string = '';
  folderUri: string = '';
  status: string = '';
  message: string = '';
  parts: string[] = [];

  static from(receipt: SaveReceipt): ReceiptWire {
    const wire: ReceiptWire = new ReceiptWire();
    wire.target = receipt.target;
    wire.folderUri = receipt.folderUri;
    wire.status = receipt.status;
    wire.message = receipt.message;
    wire.parts = receipt.parts.slice();
    return wire;
  }

  static restore(wire: ReceiptData | undefined, completed: boolean = false): SaveReceipt {
    const receipt: SaveReceipt = new SaveReceipt();
    if (wire === undefined || wire === null) { return receipt; }
    receipt.target = wire.target ?? '';
    receipt.folderUri = wire.folderUri ?? '';
    receipt.status = wire.status ?? '';
    receipt.message = wire.message ?? '';
    receipt.parts = wire.parts ?? [];
    if (receipt.status === 'pending') {
      receipt.status = 'interrupted';
      receipt.message = '上次另存结果未确认，请检查目标位置后再重试';
    } else if (completed && receipt.status === 'queued') {
      // A crash can occur after the original is committed but before delivery starts.
      receipt.status = receipt.target === 'app' ? 'local' : 'interrupted';
      receipt.message = receipt.target === 'app' ? '原件保存在应用内' : '下载已完成，尚未另存，请重试';
    }
    return receipt;
  }
}
