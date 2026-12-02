import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { DownloadItem, SavedState } from '../../../main/ets/model/Models';
import { StoreState } from '../../../main/ets/service/StoreState';
import { StatePersistence } from '../../../main/ets/service/StatePersistence';

const SCALE_PREFIX: string = 'p0-p2-scale-';

function scaleStateRoot(commonRoot: string, moduleRoot: string): string {
  // This public image reports a common filesDir even for createModuleContext.
  // Select an existing state only; never fabricate/copy it into another namespace.
  const parent: string = commonRoot.substring(0, commonRoot.lastIndexOf('/'));
  const candidates: string[] = [moduleRoot, parent + '/haps/entry/files', commonRoot];
  for (const root of candidates) {
    try { if (fs.statSync(root + '/download-state.json').isFile()) { return root; } } catch (error) {}
  }
  throw new Error('Production state not found in ' + candidates.join(', '));
}

/** Opt-in test tooling only, never part of the normal suite or production package. */
export default function scaleFixtureTest() {
  describe('ScaleFixture', () => {
    it('prepare_or_restore_isolated_scale_images', 0, async (): Promise<void> => {
      const application = abilityDelegatorRegistry.getAbilityDelegator().getAppContext().getApplicationContext();
      const context = application.createModuleContext('entry');
      const root: string = scaleStateRoot(application.filesDir, context.filesDir);
      console.info('ScaleFixture production root: ' + root);
      const mode = abilityDelegatorRegistry.getArguments().parameters['-s scaleFixture'];
      const path: string = root + '/download-state.json';
      const backup: string = root + '/p0-p2-scale-backup.json';
      const folder: string = root + '/p0-p2-scale-images';
      const writer: StatePersistence = new StatePersistence();
      const current: SavedState | undefined = StoreState.parse(fs.readTextSync(path));
      if (current === undefined) { throw new Error('Current fixture state is unreadable'); }
      if (mode === 'restore') {
        const original: SavedState | undefined = StoreState.parse(fs.readTextSync(backup));
        if (original === undefined) { throw new Error('Scale backup is unreadable'); }
        const originalIds: Set<string> = new Set<string>(original.downloads.map((item: DownloadItem): string => item.id));
        if (current.zips.length > 0 || current.batches.length > 0 || current.downloads.some(
          (item: DownloadItem): boolean => !item.id.startsWith(SCALE_PREFIX) && !originalIds.has(item.id))) {
          throw new Error('Unexpected records; preserve current state and backup');
        }
        expect(writer.save(path, StoreState.serialize(original))).assertTrue();
        if (fs.accessSync(folder)) {
          for (const name of fs.listFileSync(folder)) { fs.unlinkSync(folder + '/' + name); }
          fs.rmdirSync(folder);
        }
        fs.unlinkSync(backup);
        return;
      }
      // These exact loopback sources belong to this isolated device acceptance fixture.
      // Refuse real libraries rather than relying solely on a command-line acknowledgement.
      if (mode !== 'prepare' || current.zips.length > 0 || current.batches.length > 0
        || current.downloads.some((item: DownloadItem): boolean =>
          !item.sourcePage.startsWith('http://127.0.0.1:18782/'))
        || fs.accessSync(backup) || fs.accessSync(folder)) {
        throw new Error('Scale seeding requires the isolated loopback fixture and no previous seed');
      }
      expect(writer.save(backup, StoreState.serialize(current))).assertTrue();
      fs.mkdirSync(folder, true);
      const resources = context.getApplicationContext().createModuleContext('entry_test').resourceManager;
      const bytes: Uint8Array = resources.getRawFileContentSync('library-enhancements/edit-oracle.png');
      const added: DownloadItem[] = [];
      for (let index: number = 0; index < 1000; index++) {
        const item: DownloadItem = new DownloadItem();
        item.id = SCALE_PREFIX + index.toString();
        item.name = 'scale-' + (index + 1).toString().padStart(4, '0') + '.png';
        item.path = folder + '/' + item.name;
        item.url = 'https://fixture.invalid/p0-p2-scale/' + item.name;
        item.sourcePage = 'https://fixture.invalid/p0-p2-scale';
        item.collectionId = 'p0-p2-scale'; item.collectionName = 'P0-P2 千图夹具';
        item.status = 'completed'; item.imageWidth = 300; item.imageHeight = 400;
        item.size = bytes.byteLength; item.processed = bytes.byteLength; item.total = bytes.byteLength;
        item.createdAt = Date.now() - index * 60000; item.finishedAt = item.createdAt;
        const file: fs.File = fs.openSync(item.path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
        try { expect(fs.writeSync(file.fd, bytes.buffer)).assertEqual(bytes.byteLength); }
        finally { fs.closeSync(file); }
        added.push(item);
        if ((index + 1) % 32 === 0) {
          await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 0); });
        }
      }
      current.downloads = added.concat(current.downloads);
      expect(writer.save(path, StoreState.serialize(current))).assertTrue();
      expect(fs.listFileSync(folder).length).assertEqual(1000);
    });
  });
}
