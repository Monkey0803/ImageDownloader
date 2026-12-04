import { Palette } from '../theme/Tokens';
import { ShellRoot } from '../view/shell/ShellRoot';
import { ShellViewModel } from '../viewmodel/ShellViewModel';

/**
 * 应用入口（组合根）。
 *
 * 壳层状态、生命周期、装配与导航在 `ShellViewModel`；
 * HdsNavigation / HdsTabs / 浮层在 `view/shell/ShellRoot`。
 * 这里只保留页面级生命周期转发与根容器，保证 `@Entry` 的返回链和页面可见性仍由 Index 接收。
 */
@Entry
@ComponentV2
struct Index {
  @Local private shell: ShellViewModel = new ShellViewModel();

  onPageShow(): void {
    this.shell.show();
  }

  onPageHide(): void {
    this.shell.hide();
  }

  onBackPress(): boolean {
    return this.shell.back();
  }

  build() {
    Stack() {
      ShellRoot({ shell: this.shell })
    }
    .width('100%').height('100%').backgroundColor(Palette.bg)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
