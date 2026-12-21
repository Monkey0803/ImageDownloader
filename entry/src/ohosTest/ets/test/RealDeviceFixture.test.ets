import { application } from '@kit.AbilityKit';
import { testModuleContext } from '../util/TestModuleContext';
import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { DownloadItem, SavedState } from '../../../main/ets/model/Models';
import { StoreState } from '../../../main/ets/service/StoreState';
import { StatePersistence } from '../../../main/ets/service/StatePersistence';
import { QaFixtureFiles } from '../util/FixtureFiles';
import { QaRealFixturePlan, QaUiFixtureAsset } from '../util/RealFixturePlan';

class QaRealBaseline {
  ids: string[] = [];
  batches: number = 0;
  settled: boolean = false;
  root: string = '';
}

class QaRealManifest {
  version: number = 1;
  run: string = '';
  ids: string[] = [];
  names: string[] = [];
  autoplay: boolean = true;
}

function writeQaImage(path: string, bytes: Uint8Array): void {
  try {
    const file: fs.File = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try { expect(fs.writeSync(file.fd, bytes.buffer)).assertEqual(bytes.byteLength); }
    finally { fs.closeSync(file); }
  } catch (error) {
    console.error('RealDeviceFixture.test.writeQaImage failed');
    throw error as Error;
  }
}

async function yieldQaIo(index: number): Promise<void> {
  if ((index + 1) % 32 === 0) {
    await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 0); });
  }
}

/** Explicit opt-in only. Never restores an old whole-library snapshot over current user data. */
export default function realDeviceFixtureTest() {
  describe('RealDeviceFixture', () => {
    it('append_or_remove_only_owned_real_device_fixtures', 0, async (): Promise<void> => {
      const parameters = abilityDelegatorRegistry.getArguments().parameters;
      const runValue = parameters['-s qaRun'];
      if (typeof runValue !== 'string') { throw new Error('qaRun is required'); }
      const prefix: string = QaRealFixturePlan.prefix(runValue);
      const appContext = abilityDelegatorRegistry.getAbilityDelegator().getAppContext().getApplicationContext();
      const entry = await application.createModuleContext(appContext, 'entry');
      const root: string = QaFixtureFiles.stateRoot(appContext.filesDir, entry.filesDir, true);
      const statePath: string = root + '/download-state.json';
      const folder: string = root + '/perfqa-' + runValue;
      const manifestPath: string = folder + '/manifest.json';
      const writer: StatePersistence = new StatePersistence();
      const stateText: string = fs.readTextSync(statePath);
      const parsed: SavedState | undefined = StoreState.parse(stateText);
      if (parsed === undefined) { throw new Error('Unreadable production state'); }
      const state: SavedState = StoreState.normalized(parsed);
      if (parameters['-s realFixture'] === 'inspect') {
        const baseline: QaRealBaseline = new QaRealBaseline();
        baseline.ids = state.downloads.map((item: DownloadItem): string => item.id);
        baseline.batches = state.batches.length;
        baseline.settled = state.downloads.every((item: DownloadItem): boolean =>
          ['completed', 'failed', 'cancelled'].includes(item.status));
        baseline.root = root;
        await abilityDelegatorRegistry.getAbilityDelegator().print('QA_BASELINE ' + JSON.stringify(baseline) + '\n');
        return;
      }
      if (parameters['-s realFixture'] === 'cleanup') {
        const manifest: QaRealManifest = JSON.parse(fs.readTextSync(manifestPath));
        if (manifest.version !== 1 || manifest.run !== runValue || !Array.isArray(manifest.ids)
          || !Array.isArray(manifest.names) || typeof manifest.autoplay !== 'boolean') {
          throw new Error('Invalid real-device fixture manifest');
        }
        const allowed: Set<string> = new Set<string>(manifest.names.concat(['manifest.json', 'baseline-state.json']));
        const files: string[] = fs.listFileSync(folder);
        if (files.some((name: string): boolean => !allowed.has(name))) { throw new Error('Unexpected QA directory files'); }
        state.downloads = QaRealFixturePlan.remove(state.downloads, manifest.ids, runValue, folder);
        state.galleryAutoplay = manifest.autoplay;
        expect(writer.save(statePath, StoreState.serialize(state))).assertTrue();
        for (let index: number = 0; index < files.length; index++) {
          if (files[index] === 'manifest.json' || files[index] === 'baseline-state.json') { continue; }
          fs.unlinkSync(folder + '/' + files[index]); await yieldQaIo(index);
        }
        if (fs.accessSync(folder + '/baseline-state.json')) { fs.unlinkSync(folder + '/baseline-state.json'); }
        fs.unlinkSync(manifestPath); fs.rmdirSync(folder);
        return;
      }
      if (parameters['-s realFixture'] !== 'prepare' || fs.accessSync(folder)
        || state.batches.length > 0 || state.downloads.some((item: DownloadItem): boolean =>
          !['completed', 'failed', 'cancelled'].includes(item.status))) {
        throw new Error('Need a new QA run with a settled queue');
      }
      const expectedValue = parameters['-s qaExpectedIds'];
      if (typeof expectedValue !== 'string') { throw new Error('qaExpectedIds baseline is required'); }
      const expected: Set<string> = new Set<string>(expectedValue.split(',').filter((id: string): boolean => id.length > 0));
      if (expected.size !== state.downloads.length || state.downloads.some(
        (item: DownloadItem): boolean => !expected.has(item.id))) {
        throw new Error('Production record IDs do not match the verified baseline');
      }
      fs.mkdirSync(folder, true);
      expect(writer.save(folder + '/baseline-state.json', stateText)).assertTrue();
      const manifest: QaRealManifest = new QaRealManifest();
      manifest.run = runValue; manifest.autoplay = state.galleryAutoplay;
      const resources = (await testModuleContext()).resourceManager;
      const uiProfile: boolean = parameters['-s qaProfile'] === 'ui';
      const uiAssets: QaUiFixtureAsset[] = uiProfile ? QaRealFixturePlan.uiAssets() : [];
      const count: number = uiProfile ? uiAssets.length : 1020;
      const still: Uint8Array = resources.getRawFileContentSync('library-enhancements/edit-oracle.png');
      const animated: Uint8Array = resources.getRawFileContentSync('performance/animated-640.gif');
      const added: DownloadItem[] = [];
      for (let index: number = 0; index < count; index++) {
        const motion: boolean = index >= 1000;
        const ordinal: number = motion ? index - 999 : index + 1;
        const kind: string = motion ? 'motion' : 'static';
        const item: DownloadItem = new DownloadItem();
        item.id = prefix + kind + '-' + ordinal.toString();
        item.name = 'PerfQA-' + kind + '-' + ordinal.toString().padStart(4, '0') + (motion ? '.gif' : '.png');
        item.path = folder + '/' + item.name;
        item.url = 'https://fixture.invalid/' + runValue + '/' + item.name;
        item.sourcePage = 'https://fixture.invalid/' + runValue + '/' + kind;
        item.collectionId = prefix + kind; item.collectionName = motion ? 'PerfQA 20 动图' : 'PerfQA 1000 静图';
        item.status = 'completed'; item.animated = motion;
        item.imageWidth = motion ? 640 : 300; item.imageHeight = motion ? 640 : 400;
        let bytes: Uint8Array = motion ? animated : still;
        if (uiProfile) {
          const asset: QaUiFixtureAsset = uiAssets[index];
          item.id = prefix + 'ui-' + (index + 1).toString();
          item.name = 'PerfQA-UI-' + asset.name;
          item.path = folder + '/' + item.name;
          item.url = 'https://fixture.invalid/' + runValue + '/' + item.name;
          item.kind = asset.kind; item.animated = asset.animated;
          item.imageWidth = asset.width; item.imageHeight = asset.height;
          item.collectionId = prefix + 'ui'; item.collectionName = 'UI QA · ' + runValue;
          bytes = resources.getRawFileContentSync(asset.raw);
        }
        item.size = bytes.byteLength; item.processed = bytes.byteLength; item.total = bytes.byteLength;
        item.createdAt = Date.now() - ordinal * 1000; item.finishedAt = item.createdAt;
        added.push(item); manifest.ids.push(item.id); manifest.names.push(item.name);
      }
      // Manifest exists before image IO; a partial preparation can always run cleanup.
      expect(writer.save(manifestPath, JSON.stringify(manifest))).assertTrue();
      for (let index: number = 0; index < added.length; index++) {
        writeQaImage(added[index].path, uiProfile ? resources.getRawFileContentSync(uiAssets[index].raw)
          : index >= 1000 ? animated : still); await yieldQaIo(index);
      }
      // File creation yields to the event loop. Never commit its earlier state snapshot.
      const latestParsed: SavedState | undefined = StoreState.parse(fs.readTextSync(statePath));
      if (latestParsed === undefined) { throw new Error('Latest production state is unreadable'); }
      const latest: SavedState = StoreState.normalized(latestParsed);
      latest.downloads = QaRealFixturePlan.merge(latest.downloads, added, runValue, folder);
      manifest.autoplay = latest.galleryAutoplay;
      // No await from this reread through manifest/state commit.
      expect(writer.save(manifestPath, JSON.stringify(manifest))).assertTrue();
      expect(writer.save(statePath, StoreState.serialize(latest))).assertTrue();
      expect(manifest.ids.length).assertEqual(count);
      await abilityDelegatorRegistry.getAbilityDelegator().print('QA_FIXTURE ' + JSON.stringify(manifest) + '\n');
    });
  });
}
