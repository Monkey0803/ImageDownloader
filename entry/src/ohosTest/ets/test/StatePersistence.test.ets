import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { StatePersistence } from '../../../main/ets/service/StatePersistence';

function stateTestFolder(): string {
  try {
    const folder: string = abilityDelegatorRegistry.getAbilityDelegator().getAppContext().filesDir
      + '/state-persistence-qa-' + Date.now().toString();
    fs.mkdirSync(folder, true);
    return folder;
  } catch (error) {
    console.error('StatePersistence.test.stateTestFolder failed');
    throw error as Error;
  }
}

function removeStateTestFolder(folder: string): void {
  try {
    for (const name of fs.listFileSync(folder)) { fs.unlinkSync(folder + '/' + name); }
    fs.rmdirSync(folder);
  } catch (error) {
    console.error('StatePersistence.test.removeStateTestFolder failed');
    throw error as Error;
  }
}

function progressCommit(writer: StatePersistence, path: string, text: string): Promise<boolean> {
  return new Promise<boolean>((resolve: (ok: boolean) => void, reject: (error: Error) => void): void => {
    const timeout: number = setTimeout((): void => reject(new Error('进度保存超时')), 5000);
    writer.progress(path, text, (ok: boolean): void => { clearTimeout(timeout); resolve(ok); });
  });
}

export default function statePersistenceTest() {
  describe('StatePersistenceNative', () => {
    it('async_progress_writes_real_utf8_bytes_and_leaves_no_temp_files', 0, async () => {
      const folder: string = stateTestFolder();
      const path: string = folder + '/state.json';
      const writer: StatePersistence = new StatePersistence();
      try {
        expect(writer.save(path, '初始状态')).assertTrue();
        expect(await progressCommit(writer, path, '进度：已接收图片')).assertTrue();
        expect(fs.readTextSync(path)).assertEqual('进度：已接收图片');
        expect(fs.listFileSync(folder).length).assertEqual(1);
      } finally { removeStateTestFolder(folder); }
    });

    it('critical_commit_supersedes_inflight_progress_before_next_progress_commit', 0, async () => {
      const folder: string = stateTestFolder();
      const path: string = folder + '/state.json';
      const writer: StatePersistence = new StatePersistence();
      let staleReports: number = 0;
      try {
        expect(writer.save(path, 'original')).assertTrue();
        writer.progress(path, 'stale', (ok: boolean): void => { staleReports++; });
        expect(writer.save(path, 'deleted')).assertTrue();
        expect(fs.readTextSync(path)).assertEqual('deleted');
        expect(await progressCommit(writer, path, 'latest')).assertTrue();
        expect(staleReports).assertEqual(0);
        expect(fs.readTextSync(path)).assertEqual('latest');
        expect(fs.listFileSync(folder).length).assertEqual(1);
      } finally { removeStateTestFolder(folder); }
    });
  });
}
