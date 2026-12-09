import { describe, expect, it } from '@ohos/hypium';
import { abilityDelegatorRegistry, Driver, ON } from '@kit.TestKit';

/** Confirms the retired batch parsing page stays absent from the discovery toolbar. */
export default function batchPagesUiTest() {
  describe('BatchPagesUi', (): void => {
    it('does_not_expose_the_retired_batch_parsing_page', 0, async (): Promise<void> => {
      const args = abilityDelegatorRegistry.getArguments();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const driver: Driver = Driver.create();
      await delegator.startAbility({ bundleName: args.bundleName, abilityName: 'EntryAbility', moduleName: 'entry' });
      await driver.delayMs(1000);
      expect(await driver.waitForComponent(ON.id('batch-link-entry'), 1000) === null).assertTrue();
    });
  });
}
