import { fileIo as fs } from '@kit.CoreFileKit';

/** Shared resolution of an existing production state; never creates an alternate state. */
export class QaFixtureFiles {
  static stateRoot(commonRoot: string, moduleRoot: string, strictProduction: boolean = false): string {
  // This public image reports a common filesDir even for createModuleContext.
  // Select an existing state only; never fabricate/copy it into another namespace.
  const parent: string = commonRoot.substring(0, commonRoot.lastIndexOf('/'));
  const production: string = parent + '/haps/entry/files';
  const candidates: string[] = strictProduction ? [production] : [production, moduleRoot, commonRoot];
  for (const root of candidates) {
    try { if (fs.statSync(root + '/download-state.json').isFile()) { return root; } } catch (error) {}
  }
  throw new Error('Production state not found in ' + candidates.join(', '));
}

}
