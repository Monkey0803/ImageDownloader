import { application, common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry } from '@kit.TestKit';

export function testModuleContext(): Promise<common.Context> {
  const context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext();
  return application.createModuleContext(context, 'entry_test');
}
