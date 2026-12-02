import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

class PendingStateWrite {
  path: string;
  text: string;
  revision: number;
  report: (ok: boolean) => void;

  constructor(path: string, text: string, revision: number, report: (ok: boolean) => void) {
    this.path = path; this.text = text; this.revision = revision; this.report = report;
  }
}

/** Atomic state files. Critical commits remain synchronous; progress IO is serialized and coalesced. */
export class StatePersistence {
  private revision: number = 0;
  private pending: PendingStateWrite | undefined = undefined;
  private running: boolean = false;

  /** Invalidate before snapshot serialization too: a failed newer snapshot must stay reported. */
  invalidate(): void {
    this.revision++;
    this.pending = undefined;
  }

  save(path: string, text: string): boolean {
    // A late progress write may finish its IO but must never publish over this commit.
    this.invalidate();
    const temp: string = path + '.tmp';
    let file: fs.File | undefined = undefined;
    try {
      const bytes: Uint8Array = new util.TextEncoder().encodeInto(text);
      file = fs.openSync(temp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      if (fs.writeSync(file.fd, bytes.buffer) !== bytes.byteLength) { throw new Error('状态写入不完整'); }
      fs.closeSync(file); file = undefined;
      fs.renameSync(temp, path);
      return true;
    } catch (error) {
      if (file !== undefined) { try { fs.closeSync(file); } catch (closeError) {} }
      this.remove(temp);
      return false;
    }
  }

  progress(path: string, text: string, report: (ok: boolean) => void): void {
    this.pending = new PendingStateWrite(path, text, ++this.revision, report);
    if (!this.running) { this.drain(); }
  }

  private async drain(): Promise<void> {
    this.running = true;
    try {
      while (this.pending !== undefined) {
        const write: PendingStateWrite = this.pending;
        this.pending = undefined;
        const temp: string = write.path + '.progress.tmp';
        let file: fs.File | undefined = undefined;
        let ok: boolean = false;
        try {
          const bytes: Uint8Array = new util.TextEncoder().encodeInto(write.text);
          file = await fs.open(temp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
          if (await fs.write(file.fd, bytes.buffer) !== bytes.byteLength) { throw new Error('状态写入不完整'); }
          await fs.close(file); file = undefined;
          // No await between the revision check and rename: synchronous commits cannot interleave.
          if (write.revision === this.revision) { fs.renameSync(temp, write.path); ok = true; }
        } catch (error) {
          if (file !== undefined) { try { await fs.close(file); } catch (closeError) {} }
        } finally {
          this.remove(temp);
        }
        if (write.revision === this.revision) { write.report(ok); }
      }
    } finally { this.running = false; }
  }

  private remove(path: string): void {
    try { fs.unlinkSync(path); } catch (error) {}
  }
}
