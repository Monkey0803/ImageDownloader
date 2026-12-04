import { BusinessError } from '@kit.BasicServicesKit';
import { promptAction } from '@kit.ArkUI';
import { Control, Radius, Shadow } from '../theme/Tokens';
import { SheetStyle } from '../theme/SheetStyle';
import { ScreenMetrics } from '../theme/Metrics';

/**
 * 常驻提示的系统 CustomDialog 宿主（Index / Viewer 共用）。
 *
 * 为什么不用 `@CustomDialog` + `CustomDialogController`：那套 API 12 起已不推荐，
 * 且属 V1 家族，而本仓库已全量迁到 V2。这里走 UIContext 上的
 * `getPromptAction().openCustomDialog()`，内容用页面传入的箭头函数 builder。
 *
 * 几条行为约定：
 * - **顶部非模态**（`isModal: false` + `autoCancel: false`）：不加遮罩、不挡任务页操作，
 *   只有点「查看」/「×」才关；
 * - **表面交给弹窗容器**：宽度、圆角、阴影、底色或沉浸光感材质都在容器上，卡片只排内容。
 *   卡片自己涂白底会把 `systemMaterial` 整块盖住（AGENT.md 坑 10），所以这里给容器的
 *   底色读 `SheetStyle.background()` —— 材质生效时它是 `undefined`，把表面让给系统材质；
 * - `suspend()` 只收起、不丢内容（防窥 / 锁屏 / 被预览页盖住），`resume()` 再开；
 * - `release()` 之后一律空操作，晚到的异步提示不会再弹窗（同 `util/Toast.ets` 的套路）。
 */
@ObservedV2
export class NoticeDialogLatch {
  /** 当前要展示的文案；页面的 `@Builder` 从这里取值，因此必须在 `open()` 之前赋值。 */
  @Trace text: string = '';
  /** 后续动作；目前只有 'library'（切到图库看刚保存的图片）。 */
  @Trace action: string = '';
  /**
   * 本次弹窗的卡片宽度（vp）。页面的 `@Builder` 用它给卡片定宽。
   *
   * **不能用百分比**：部分设备 / 窗口形态下弹窗容器是「随内容宽」，`width: '92%'`
   * 会退化成 auto —— 卡片缩成内容宽、还贴在容器左边（真机实测：整条提示偏左，
   * 右侧空出一大截）。这里按窗口宽度算死，容器与卡片都定宽，水平方向由 Top 对齐居中。
   */
  cardWidth: number = 0;
  private ui: UIContext | undefined = undefined;
  private builder: (() => void) | undefined = undefined;
  private position: (() => number) | undefined = undefined;
  private fallback: ((text: string) => void) | undefined = undefined;
  private dialogId: number = -1;
  /** 每次 open 递增：旧框的 onDidDisappear 不会把新框的 id 清掉。 */
  private generation: number = 0;
  private opening: boolean = false;
  private suspended: boolean = false;
  private released: boolean = false;

  /**
   * 由页面在 `aboutToAppear` 调用一次。
   *
   * @param ui 页面 UIContext（弹窗与 Toast 一样必须绑在具体 UI 实例上）
   * @param builder 页面 `@Builder` 的箭头包装：`(): void => { this.noticeCard() }`
   * @param position 弹窗离屏幕顶部的距离（vp），随页签/页面不同
   * @param fallback 弹窗打不开时的兜底（退回一句短提示，别让提示凭空消失）
   */
  bind(ui: UIContext, builder: () => void, position: () => number,
    fallback: (text: string) => void): void {
    this.ui = ui;
    this.builder = builder;
    this.position = position;
    this.fallback = fallback;
  }

  /** 主按钮文案：只有「查看刚保存的图片」这一类提示带动作。 */
  label(): string {
    return this.action === 'library' ? '查看' : '';
  }

  present(text: string, action: string = ''): void {
    if (this.released || text.length === 0) {
      return;
    }
    this.text = text;
    this.action = action;
    if (this.suspended) {
      return;
    }
    // 内容变了只能换一个框：openCustomDialog 不支持原地改 builder 的内容。
    this.close();
    this.open();
  }

  dismiss(): void {
    this.text = '';
    this.action = '';
    this.close();
  }

  suspend(): void {
    this.suspended = true;
    this.close();
  }

  resume(): void {
    this.suspended = false;
    if (this.text.length > 0) {
      this.open();
    }
  }

  /**
   * 顶部距离随页签变化：收起旧框、按当前页签重开（内容不变）。
   *
   * 弹窗的 `offset` 只在 `open()` 时读一次，切到表头更高的图库页后旧框会压在搜索框上；
   * 页签切换时调这里让位置跟上（旧实现是 build 里现算 padding，天然会跟着动）。
   */
  relayout(): void {
    if (this.text.length === 0 || this.suspended || this.released) {
      return;
    }
    this.close();
    this.open();
  }

  release(): void {
    this.released = true;
    this.text = '';
    this.action = '';
    this.close();
  }

  private open(): void {
    const ui: UIContext | undefined = this.ui;
    const builder: (() => void) | undefined = this.builder;
    const position: (() => number) | undefined = this.position;
    if (ui === undefined || builder === undefined || position === undefined) {
      return;
    }
    if (this.opening || this.dialogId >= 0 || this.text.length === 0 || this.released || this.suspended) {
      return;
    }
    this.opening = true;
    const generation: number = ++this.generation;
    // 与页面内容同宽：窗口宽减去两侧 Layout.pagePad。定宽而不是百分比，见 cardWidth。
    this.cardWidth = ScreenMetrics.overlayWidth(Control.noticeMax);
    const offset: Offset = { dx: 0, dy: position() };
    const options: promptAction.CustomDialogOptions = {
      builder: builder,
      isModal: false,
      autoCancel: false,
      focusable: false,
      alignment: DialogAlignment.Top,
      offset: offset,
      width: this.cardWidth,
      cornerRadius: Radius.r16,
      // 材质生效时 background() 是 undefined：底色让给 systemMaterial，否则回退白卡。
      backgroundColor: SheetStyle.background(),
      backgroundBlurStyle: BlurStyle.NONE,
      // 与确认弹窗同一份沉浸光感配方（REGULAR + 品牌光 + applyShadow）。
      systemMaterial: SheetStyle.dialogMaterial(),
      shadow: Shadow.float(),
      onDidDisappear: (): void => {
        if (generation === this.generation) {
          this.dialogId = -1;
        }
      }
    };
    ui.getPromptAction().openCustomDialog(options).then((id: number): void => {
      this.opening = false;
      if (generation !== this.generation || this.released || this.suspended || this.text.length === 0) {
        this.closeId(id);
        // 在途请求已经过期；串行打开最新内容，避免多个系统弹窗同时在途。
        this.open();
        return;
      }
      this.dialogId = id;
    }).catch((error: BusinessError): void => {
      this.opening = false;
      if (generation !== this.generation) {
        this.open();
        return;
      }
      const fallback: ((text: string) => void) | undefined = this.fallback;
      if (fallback !== undefined && this.text.length > 0 && !this.suspended && !this.released) {
        fallback(this.text);
      }
      console.error('open notice dialog failed: ' + error.code.toString());
    });
  }

  private close(): void {
    // suspend / dismiss / relayout 也必须使尚未返回 id 的请求失效。
    this.generation++;
    const id: number = this.dialogId;
    this.dialogId = -1;
    if (id >= 0) {
      this.closeId(id);
    }
  }

  private closeId(id: number): void {
    const ui: UIContext | undefined = this.ui;
    if (ui === undefined) {
      return;
    }
    try {
      ui.getPromptAction().closeCustomDialog(id);
    } catch (error) {
      console.error('close notice dialog failed: ' + String(error));
    }
  }
}
