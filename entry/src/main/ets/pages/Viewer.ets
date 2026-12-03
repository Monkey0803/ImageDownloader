import { uiMotion } from '../service/UiMotionController';
import { PreviewOverlayState } from '../model/PreviewOverlayState';
import { PREVIEW_LIFECYCLE } from '../model/PreviewLifecycle';
import { common } from '@kit.AbilityKit';
import { DownloadItem } from '../model/Models';
import { SystemBars } from '../service/SystemBars';
import { PreviewOrientation } from '../service/PreviewOrientation';
import { foldState } from '../service/FoldState';
import { ActionOutcome } from '../service/FileActions';
import { StoreNotice } from '../service/DownloadStore';
import { Motion, Palette, Space } from '../theme/Tokens';
import { SheetStyle } from '../theme/SheetStyle';
import { ToastLatch } from '../util/Toast';
import { NoticeDialogLatch } from '../util/NoticeDialog';
import { ImageViewer } from '../view/Cards';
import { AppSheet } from '../view/AppSheet';
import { AppLockVeil } from '../view/AppLockVeil';
import { appLock, AppLockService } from '../service/AppLockService';
import { ViewerRequest, ViewerViewModel } from '../viewmodel/ViewerViewModel';
import { EmptyState, PersistentNotice, PillButton, RenameDialog } from '../view/Widgets';
import { SCREEN_INSETS } from '../theme/Metrics';
import { ThumbnailImages } from '../service/ThumbnailImages';

/*
 * Viewer.ets — 图片大图预览，一个**独立页面**。
 *
 * 为什么不是 Index 里的浮层：系统返回键只处理页面栈。原来图库预览是 Index 上的一层浮层，
 * 页面栈里始终只有 Index，用户按返回键就直接退出应用了。改成 router.pushUrl 推一个新页面后，
 * 返回键（以及页面自带的关闭按钮）都是 router.back()，只会退回图库。
 *
 * 参数：`{ id, rename, ids }` —— id 是 DownloadStore.downloads 里的记录 id，rename 表示这一页
 * 是否给改名入口，ids 是**调用方列表里的全部 id（按显示顺序）**，用来支持左右滑动换图。
 * 图库进来可以改名、可以滑动看下一张；任务页进来不给改名，ids 只有被点的那一张（滑不动）。
 */

@Entry
@ComponentV2
struct Viewer {
  private orientation: PreviewOrientation = new PreviewOrientation();
  /** 折展后重新选方向：同一折叠状态内只锁一次（见 PreviewOrientation）。 */
  private foldListener: () => void = (): void => { this.orientation.reapplyOnFoldChange(); };
  /** 页面是否在前台；不在前台时不要把商店里的提示取走，否则那条提示谁也看不见。 */
  @Local private visible: boolean = true;
  @Local private previewPanels: PreviewOverlayState = new PreviewOverlayState();
  /**
   * 页面提示与「销毁后不再弹」的守卫。
   *
   * 导出 / 分享 / 存相册都是异步的，`.then` 回来时页面可能已经被返回键关掉了 ——
   * 那时不应再调用 UI。`ToastLatch.release()` 之后
   * `show()` 一律空操作，所以这里不需要再自己记一个 destroyed 标志。
   */
  private toast: ToastLatch = new ToastLatch();
  @Local private vm: ViewerViewModel = new ViewerViewModel();
  @Local private renaming: boolean = false;
  @Local private renameDraft: string = '';
  /** 常驻提示：系统 CustomDialog 承载，见 util/NoticeDialog.ets。 */
  private notice: NoticeDialogLatch = new NoticeDialogLatch();
  /** 应用锁单例引用：@Monitor 只能监听组件自己的状态变量路径（同 Index）。 */
  @Local private lockState: AppLockService = appLock;
  /** 关闭请求只放行一次：避免重复点击/手势把上一页也一起 pop 掉。 */
  private closing: boolean = false;

  /**
   * 预览与上一页之间用位移动画，不用透明度或缩放。
   *
   * 大图页是全屏不透明黑底：一旦让整页透明度变化，页面表面会短暂变成透明的，
   * 系统/合成层就会在这一块露出棋盘格。这里只做整页右移（退出）/右进（进入），
   * 画面始终不透明，也避免默认缩放动画把图库、网页和页签条同时露出来。
   */
  pageTransition() {
    PageTransitionEnter({ duration: uiMotion.duration(Motion.overlay), curve: Curve.EaseOut }).translate({ x: '100%', y: 0 })
    PageTransitionExit({ duration: uiMotion.duration(Motion.normal), curve: Curve.EaseIn }).translate({ x: '100%', y: 0 })
  }

  aboutToAppear(): void {
    this.orientation.enter(this.context());
    foldState.subscribe(this.foldListener);
    this.toast.bind(this.getUIContext(), (): number => SCREEN_INSETS.safeBottom + 80);
    this.notice.bind(this.getUIContext(), (): void => { this.noticeCard() },
      (): number => SCREEN_INSETS.safeTop + 56, (text: string): void => { this.say(text); });
    const params: ViewerRequest = this.getUIContext().getRouter().getParams() as ViewerRequest;
    this.vm.start(params);
  }

  aboutToDisappear(): void {
    foldState.unsubscribe(this.foldListener);
    this.orientation.leave();
    this.vm.stop();
    if (this.vm.posterUri.length > 0) { ThumbnailImages.release(this.vm.posterUri); }
    // 取消正在展示的提示，并挡住异步文件操作的晚到回调。
    this.notice.release();
    this.toast.release();
  }

  onBackPress(): boolean {
    if (!appLock.ready || appLock.locked) { return true; }
    if (this.renaming) { this.renaming = false; return true; }
    return this.previewPanels.dismissTop();
  }

  @Builder
  private renameContent() {
    RenameDialog({ heading: '重命名图片', initial: this.renameDraft,
      onSave: (name: string): void => { this.applyRename(name); },
      onClose: (): void => { this.renaming = false; } })
  }

  onPageShow(): void {
    this.vm.refresh();
    this.visible = true;
    this.closing = false;
    SystemBars.enter('viewer', this.context());
    this.syncNoticeDialog();
    this.flushNotice();
  }

  onPageHide(): void {
    this.visible = false;
    this.syncNoticeDialog();
    this.toast.cancel();
    SystemBars.leave('viewer', this.context());
  }

  /** 应用锁遮罩盖不住系统弹窗，锁定/未就绪时要把提示收起来。 */
  @Monitor('lockState.locked')
  private lockChanged(monitor: IMonitor): void {
    this.syncNoticeDialog();
  }

  private noticeHidden(): boolean {
    return !this.visible || !appLock.ready || appLock.locked;
  }

  private syncNoticeDialog(): void {
    if (this.noticeHidden()) {
      this.notice.suspend();
    } else {
      this.notice.resume();
    }
  }

  /** 弹窗内容；表面（底色 / 圆角 / 阴影 / 沉浸光感材质）由弹窗容器渲染。 */
  @Builder
  private noticeCard() {
    PersistentNotice({ text: this.notice.text, cardWidth: this.notice.cardWidth,
      onDismiss: (): void => { this.notice.dismiss(); } })
  }

  /** 弹一句提示；页面销毁后 show() 自动空操作（见 util/Toast.ets）。 */
  private say(text: string): void {
    this.toast.show(text);
  }

  private flushNotice(): void {
    if (!this.visible) {
      return;
    }
    const notice: StoreNotice = this.vm.takeNotice();
    if (notice.text.length > 0) {
      if (notice.persistent) { this.notice.present(notice.text); }
      else { this.say(notice.text); }
    }
  }

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private close(): void {
    if (this.closing) { return; }
    this.closing = true;
    const router = this.getUIContext().getRouter();
    // 正常情况下页面栈是 [Index, Viewer]；若只剩这一页（例如被外部分享/窗口直接拉起），
    // back() 会把应用退到桌面。此时用 replaceUrl 回到 Index，避免“关预览=退出应用”。
    if (Number(router.getLength()) <= 1) {
      router.replaceUrl({ url: 'pages/Index' }).catch((error: BusinessError): void => {
        this.closing = false;
        this.say('返回失败：' + error.message);
      });
      return;
    }
    router.back();
  }

  private applyRename(name: string): void {
    this.renaming = false;
    const message: string = this.vm.renameCurrent(name);
    if (message.length > 0) { this.say(message); }
  }

  private confirmDelete(): void {
    const item: DownloadItem | undefined = this.vm.item();
    if (item === undefined) {
      return;
    }
    const missingFile: boolean = this.vm.missingOriginal();
    this.getUIContext().showAlertDialog(SheetStyle.confirmation({
      title: missingFile ? '删除图库记录' : '删除图片',
      message: missingFile ? '本地文件已不存在，将移除这条图库记录，无法从最近删除恢复；已导出的副本不受影响。' :
        '图片将移入最近删除，30 天内可恢复；已导出的副本不受影响。',
      backgroundColor: SheetStyle.background(),
      systemMaterial: SheetStyle.dialogMaterial(),
      primaryButton: {
        value: '取消', action: (): void => {
        }
      },
      secondaryButton: {
        fontColor: Palette.warning,
        value: missingFile ? '删除记录' : '删除', action: (): void => {
          try {
            if (this.vm.deleteCurrent()) { this.close(); }
          } catch (error) { this.say(String(error)); }
        }
      }
    }));
  }

  private recoverMissing(): void {
    const result: string = this.vm.recoverCurrent();
    if (result === 'started') { this.say('已开始重新下载'); return; }
    if (result === 'active_source') { this.say('同一原地址已有下载任务，完成后再试'); return; }
    if (result === 'missing_source') { this.say('这条记录没有可用的原始下载地址'); return; }
    this.say('当前记录无法重新下载');
  }

  /** 文件操作的返回值本身就是给用户看的话，直接 say 出去（空串表示不用吭声）。 */
  private report(outcome: ActionOutcome): void {
    if (outcome.message.length > 0) {
      this.say(outcome.message);
    }
  }

  @Builder
  private missingState() {
    Column() {
      EmptyState({
        glyph: 'image',
        heading: '图片已不存在',
        body: '它可能已经被删除，返回图库看看其它图片。'
      })
      Column() {
        PillButton({
          label: '返回', variant: 'primary', onAction: (): void => {
            this.close();
          }
        })
      }
      .padding({ top: Space.s24 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ left: Space.s24, right: Space.s24 })
    .backgroundColor(Palette.bg)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.vm.missing) {
        this.missingState()
      } else {
        ImageViewer({ panels: this.previewPanels,
          // 关闭动画期间继续保持画面活跃：否则 onPageHide 先把帧释放，滑出的会是一块黑底。
          foreground: (this.visible || this.closing) && PREVIEW_LIFECYCLE.foreground,
          slides: this.vm.slides,
          index: this.vm.index,
          transitionId: this.vm.transitionId,
          posterId: this.vm.posterId,
          posterUri: this.vm.posterUri,
          // V2 没有 @Link：滑动换图由子组件回传，这里改自己的状态再传下去（单向数据流）。
          onIndexChange: (next: number): void => {
            this.vm.setIndex(next);
          },
          renameAllowed: this.vm.renameAllowed,
          actionable: this.vm.local,
          missingFile: this.vm.missingOriginal(),
          canRecoverMissing: this.vm.canRecoverMissing(),
          hint: this.vm.localHint(),
          onClose: (): void => {
            this.close();
          },
          onEdit: (id: string): void => {
            this.visible = false;
            this.getUIContext().getRouter().pushUrl({ url: 'pages/ImageEditor', params: { id: id } })
              .catch((error: BusinessError): void => {
                this.visible = true;
                this.toast.show('无法打开编辑页：' + error.message);
              });
          },
          onRename: (): void => {
            this.renameDraft = this.vm.item()?.name ?? '';
            this.renaming = true;
          },
          onRecoverMissing: (): void => {
            this.recoverMissing();
          },
          onDeleteMissing: (): void => {
            this.confirmDelete();
          },
          onSaveToGallery: (): void => {
            const prompt: string = this.vm.savePrompt();
            if (prompt === 'again') {
              this.getUIContext().showAlertDialog(SheetStyle.confirmation({ title: '再保存一份',
                message: '这张图片此前已存入系统相册，是否再保存一份？',
                backgroundColor: SheetStyle.background(),
                systemMaterial: SheetStyle.dialogMaterial(),
                primaryButton: { value: '取消', action: (): void => {} },
                secondaryButton: { value: '再保存', action: (): void => { this.vm.saveToGallery(true); } }
              }));
            } else if (prompt === 'interrupted') {
              this.getUIContext().showAlertDialog(SheetStyle.confirmation({ title: '再次另存',
                message: '上次保存结果未确认。请先检查目标位置，避免产生重复副本。',
                backgroundColor: SheetStyle.background(),
                systemMaterial: SheetStyle.dialogMaterial(),
                primaryButton: { value: '取消', action: (): void => {} },
                secondaryButton: { value: '仍要另存', action: (): void => { this.vm.saveToGallery(); } }
              }));
            } else { this.vm.saveToGallery(); }
          },
          onShare: (): void => {
            this.vm.share(this.context()).then((outcome: ActionOutcome): void => { this.report(outcome); });
          },
          onExport: (): void => {
            this.vm.export(this.context()).then((outcome: ActionOutcome): void => { this.report(outcome); });
          },
          onDelete: (): void => {
            this.confirmDelete();
          }
        })
      }

      AppSheet({ visible: this.renaming, initialSize: SheetSize.FIT_CONTENT,
        onDismiss: (): void => { this.renaming = false; } }) {
        this.renameContent()
      }
      if (!appLock.ready || appLock.locked) { AppLockVeil() }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
