import { describe, expect, it } from '@ohos/hypium';
import { abilityDelegatorRegistry, Driver, ON, Component } from '@kit.TestKit';

/** Opt-in only. Default reviews without enqueue; batchCommit explicitly enables fixture downloads. */
export default function batchPagesUiTest() {
  describe('BatchPagesUi', (): void => {
    it('pastes_multiple_sources_and_reviews_selected_images', 0, async (): Promise<void> => {
      const args = abilityDelegatorRegistry.getArguments();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const driver: Driver = Driver.create();
      await delegator.startAbility({ bundleName: args.bundleName, abilityName: 'EntryAbility', moduleName: 'entry' });
      await driver.delayMs(1000);
      // 批量链接是发现页工具栏里的图标入口，打开后是一个独立的 HDS 页面。
      await (await driver.waitForComponent(ON.id('batch-link-entry'), 15000)).click();
      const editor: Component = await driver.waitForComponent(ON.type('TextArea'), 10000);
      const zip: boolean = args.parameters['-s batchZip'] === 'true';
      await (await driver.findComponent(ON.text(zip ? 'ZIP' : '单张'))).click();
      const supplied: Object | undefined = args.parameters['-s batchInput'];
      const input: string = typeof supplied === 'string' ? supplied.split('|').join('\n')
        : 'http://127.0.0.1:18767/one.html\nhttp://127.0.0.1:18767/two\n'
          + 'http://127.0.0.1:18767/login.html\nhttp://127.0.0.1:18767/a.png';
      await editor.inputText(input);
      // 输入法可能先消费一次返回；确保已回到发现页后再打开批量页验证文本仍在。
      await driver.pressBack();
      if (await driver.waitForComponent(ON.id('batch-link-entry'), 1500) === null) { await driver.pressBack(); }
      await (await driver.waitForComponent(ON.id('batch-link-entry'), 10000)).click();
      await (await driver.waitForComponent(ON.text('解析并预览'), 10000)).click();
      const expected: Object | undefined = args.parameters['-s batchExpected'];
      const count: string = typeof expected === 'string' ? expected : '6';
      const waitSelected = async (value: number): Promise<void> => {
        const node: Component = await driver.waitForComponent(ON.id('batch-metric-selected'), 60000);
        for (let attempt: number = 0; attempt < 80; attempt++) {
          if (await node.getText() === value.toString()) { return; }
          await driver.delayMs(250);
        }
        expect(await node.getText()).assertEqual(value.toString());
      };
      await waitSelected(Number(count));
      const mode: Component = await driver.findComponent(ON.id('batch-mode-chip'));
      expect(await mode.getText()).assertEqual(zip ? '每个网页一个 ZIP' : '单图下载');
      let selected: number = Number(count);
      if (args.parameters['-s batchDeselect'] === 'true') {
        await (await driver.findComponent(ON.id('batch-select-line-1-0'))).click();
        selected--;
        await waitSelected(selected);
      }
      if (args.parameters['-s batchHandleFixture'] === 'true') {
        const sources: Component = await driver.findComponent(ON.id('batch-source-groups'));
        await (await sources.scrollSearch(ON.text('打开网页处理'))).click();
        // 标题已移除；处理态由底部「返回结果」按钮标识，返回走页面返回语义。
        await driver.waitForComponent(ON.text('返回结果'), 5000);
        await driver.pressBack();
        await waitSelected(selected);
        await (await sources.scrollSearch(ON.text('重试此页'))).click();
        await driver.delayMs(500);
        await waitSelected(selected);
      }
      const confirm: Component = await driver.findComponent(ON.text('加入任务 · ' + selected.toString() + ' 张'));
      expect(await confirm.getText()).assertEqual('加入任务 · ' + selected.toString() + ' 张');
      if (args.parameters['-s batchCommit'] === 'true') { await confirm.click(); await driver.delayMs(3000); }
    });
  });
}
