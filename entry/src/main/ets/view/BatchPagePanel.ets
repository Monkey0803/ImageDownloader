import { common } from '@kit.AbilityKit';
import { LengthMetrics } from '@kit.ArkUI';
import { DiscoverViewModel } from '../viewmodel/DiscoverViewModel';
import { BatchPageGroup } from '../service/BatchPageGroups';
import { BatchPageResolver } from '../service/BatchPageResolver';
import { BatchLinkRow, BatchLinkStatus } from '../service/BatchLinks';
import { PictureItem } from '../model/Models';
import { ROUTE_BATCH_PAGE } from '../model/Navigation';
import { Thumb } from './Thumb';
import {
  IconButton, MODE_LABELS, PictureSelectionButton, SectionHead, SettingSelect
} from './Widgets';
import { BatchSourceCard } from './BatchSourceCard';
import { AppSegmentButton } from './AppSegmentButton';
import { Glyph } from './Icons';
import { Control, Font, Palette, Radius, Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { ResponsiveLayout } from '../util/ResponsiveLayout';
import { PreviewOrientation } from '../service/PreviewOrientation';
import { SystemBars } from '../service/SystemBars';
import { DownloadReview } from './shell/DownloadReview';

export const BATCH_PAGE_NAME: string = ROUTE_BATCH_PAGE;
const NAME_IDS: string[] = ['original', 'numbered'];
const NAME_LABELS: string[] = ['原文件名', '网页标题＋序号'];
const NAME_OPTIONS: SelectOption[] = NAME_LABELS.map((label: string): SelectOption => ({ value: label }));

/**
 * 批量链接页：编辑、审核、网页处理都在同一个 HDS 页面里完成。
 *
 * 页面跟着 `batchOpen` 出栈；入栈由发现页的入口按钮直接 push（走 HDS 默认转场动画）。
 * Web 随页面存在而挂载，审核阶段的解析直接用同一块 Web，「打开网页处理」只是把工作区
 * 让开、把 Web 露出来，不重建组件（控制器一旦解绑 17100001）。
 */
@ComponentV2
export struct BatchPagePanel {
  @Require @Param discover: DiscoverViewModel;
  @Param active: boolean = true;
  @Event onPreview: (picture: PictureItem, referer: string) => void =
    (picture: PictureItem, referer: string): void => {};

  @Local private pageWidth: number = ScreenMetrics.width();

  private sideLeft(): number { return ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft); }
  private sideRight(): number { return ScreenMetrics.sideInset(SCREEN_INSETS.safeRight); }
  private contentWidth(): number { return Math.max(0, this.pageWidth - this.sideLeft() - this.sideRight()); }

  @Builder
  private batchPage() {
    Stack({ alignContent: Alignment.TopStart }) {
      DownloadReview({ discover: this.discover, active: this.active })
      ForEach(this.discover.batchBrowsers(), (browser: BatchPageResolver, index: number) => {
        Web({ src: 'about:blank', controller: browser.controller() })
          .javaScriptAccess(true).domStorageAccess(true).width('100%').height('100%')
          .onControllerAttached((): void => { browser.ready(); })
          .onPageBegin((event): void => { browser.pageBegan(event.url); })
          .onPageEnd((event): void => { browser.pageEnded(event.url); })
          .onErrorReceive((event: OnErrorReceiveEvent): void => {
            if (event.request.isMainFrame()) { browser.pageFailed(); }
          })
          .opacity(this.discover.batchHandling && index === 0 ? 1 : 0)
          .hitTestBehavior(this.discover.batchHandling && index === 0
            ? HitTestMode.Default : HitTestMode.None)
      }, (browser: BatchPageResolver, index: number): string => this.discover.batchBrowserKey(index))

      Column() {
        if (this.discover.batchStage === 'review') {
          this.reviewContent()
        } else {
          this.editorContent()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Palette.bg)
      .opacity(this.discover.batchHandling ? 0 : 1)
      .hitTestBehavior(this.discover.batchHandling ? HitTestMode.None : HitTestMode.Default)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Palette.bg)
    .onSizeChange((_oldSize: SizeOptions, nextSize: SizeOptions): void => {
      this.pageWidth = Number(nextSize.width);
    })
  }

  // ------------------------------------------------------------------ 编辑态

  @Builder
  private editorContent() {
    Scroll() {
      Column({ space: Space.s16 }) {
        Column() {
          TextArea({ placeholder: '每行一条图片直链或网页 URL', text: this.discover.batchText })
            .fontSize(Font.body).fontColor(Palette.fontPrimary)
            .backgroundColor(Palette.cardSunken).borderRadius(Radius.r8)
            .height(150).width('100%')
            .onChange((value: string): void => { this.discover.setBatchText(value); })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(Space.s12)
        .backgroundColor(Palette.card)
        .borderRadius(Radius.r12)

        if (this.discover.batchReport.rows.length > 0) {
          Column({ space: Space.s8 }) {
            SectionHead({
              heading: '解析结果',
              meta: '可导入 ' + this.discover.batchReport.urls.length.toString() + ' 条',
              actionLabel: this.discover.batchProbing ? '跳过检查'
                : (this.discover.batchReport.pending > 0
                  ? '检查待确认 · ' + this.discover.batchReport.pending.toString() : ''),
              onAction: (): void => {
                if (this.discover.batchProbing) { this.discover.skipBatchProbe(); }
                else { this.discover.startBatchCheck(); }
              }
            })
            Column({ space: Space.s4 }) {
              ForEach(this.discover.batchReport.rows, (row: BatchLinkRow) => {
                this.batchRow(row)
              }, (row: BatchLinkRow): string => row.line.toString() + '|' + row.status + '|'
                + row.reason + '|' + row.url)
            }
            .width('100%')
          }
          .width('100%')
        }

        if (this.discover.batchProbeLabel.length > 0) {
          Text(this.discover.batchProbeLabel)
            .fontSize(Font.caption)
            .fontColor(this.discover.batchProbing ? Palette.brand : Palette.fontTertiary)
            .width('100%')
        }

        Column({ space: Space.s8 }) {
          SectionHead({ heading: '导出设置' })
          Column({ space: Space.s8 }) {
            Text('下载方式')
              .fontSize(Font.body)
              .lineHeight(Font.bodyLine)
              .fontColor(Palette.fontPrimary)
              .width('100%')
            AppSegmentButton({
              labels: MODE_LABELS,
              selectedIndex: this.discover.mode === 'zip' ? 1 : 0,
              config: { dense: true },
              onSelectedIndexChange: (index: number): void => {
                this.discover.mode = index === 1 ? 'zip' : 'single';
              }
            })
            if (ResponsiveLayout.stackedDetails(ScreenMetrics.width(), SCREEN_INSETS.fontScale)) {
              Column({ space: Space.s8 }) {
                Text('文件命名').fontSize(Font.body).fontColor(Palette.fontPrimary)
                SettingSelect({ options: NAME_OPTIONS, selectedIndex: NAME_IDS.indexOf(this.discover.nameMode),
                  label: NAME_LABELS[NAME_IDS.indexOf(this.discover.nameMode)],
                  onPick: (index: number): void => { this.discover.nameMode = NAME_IDS[index]; } })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            } else {
              Row({ space: Space.s8 }) {
                Text('文件命名').fontSize(Font.body).fontColor(Palette.fontPrimary).layoutWeight(1)
                SettingSelect({ options: NAME_OPTIONS, selectedIndex: NAME_IDS.indexOf(this.discover.nameMode),
                  label: NAME_LABELS[NAME_IDS.indexOf(this.discover.nameMode)],
                  onPick: (index: number): void => { this.discover.nameMode = NAME_IDS[index]; } })
              }
              .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(Space.s12)
          .backgroundColor(Palette.card)
          .borderRadius(Radius.r12)
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      // 内容不足一屏时 Scroll 会把内容居中（顶部留出大块空白），撑到一屏高让它从顶部开始。
      .constraintSize({ minHeight: ScreenMetrics.height() })
      .padding({
        left: this.sideLeft(), right: this.sideRight(), top: Space.s12,
        bottom: SCREEN_INSETS.safeBottom + Space.s12
      })
    }
    .width('100%').height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  private batchRow(row: BatchLinkRow) {
    Row({ space: Space.s8 }) {
      Text(this.batchStatusLabel(row.status))
        .fontSize(Font.caption)
        .fontColor(this.batchStatusColor(row.status))
        .width(40)
      Column({ space: Space.s2 }) {
        Text(row.url)
          .fontSize(Font.caption)
          .fontColor(Palette.fontPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        if (row.reason.length > 0) {
          Text(row.reason)
            .fontSize(Font.caption)
            .fontColor(Palette.fontTertiary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: Space.s8, right: Space.s8, top: Space.s8, bottom: Space.s8 })
    .backgroundColor(Palette.card)
    .borderRadius(Radius.r8)
  }

  private batchStatusLabel(status: string): string {
    if (status === BatchLinkStatus.PAGE) { return '网页'; }
    if (status === BatchLinkStatus.VALID) { return '有效'; }
    if (status === BatchLinkStatus.PENDING) { return '待确认'; }
    if (status === BatchLinkStatus.DUPLICATE) { return '重复'; }
    return '无效';
  }

  private batchStatusColor(status: string): ResourceColor {
    if (status === BatchLinkStatus.PAGE) { return Palette.brand; }
    if (status === BatchLinkStatus.VALID) { return Palette.confirm; }
    if (status === BatchLinkStatus.PENDING) { return Palette.warning; }
    if (status === BatchLinkStatus.DUPLICATE) { return Palette.fontTertiary; }
    return Palette.alert;
  }

  // ------------------------------------------------------------------ 审核态

  @Builder
  private metric(label: string, value: number, tone: ResourceColor, numberId: string) {
    Column({ space: Space.s2 }) {
      Text(value.toString())
        .id(numberId)
        .fontSize(Font.sectionTitle)
        .lineHeight(Font.sectionLine)
        .fontWeight(FontWeight.Medium)
        .fontColor(tone)
      Text(label)
        .fontSize(Font.caption)
        .lineHeight(Font.captionLine)
        .fontColor(Palette.fontSecondary)
    }
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private modeChip() {
    Row({ space: Space.s4 }) {
      Glyph({
        glyph: this.discover.batchReviewZip ? 'archive' : 'image',
        glyphSize: 14,
        glyphTone: Palette.brand,
        glyphWeight: 1.9
      })
      Text(this.discover.batchModeLabel)
        .id('batch-mode-chip')
        .fontSize(Font.caption)
        .lineHeight(Font.captionLine)
        .fontColor(Palette.brand)
        .maxLines(1)
    }
    .constraintSize({ minHeight: Control.chip })
    .padding({ left: Space.s6, right: Space.s6 })
    .borderRadius(Radius.r4)
    .backgroundColor(Palette.brandFaint)
  }

  @Builder
  private reviewSummaryCard() {
    Column({ space: Space.s8 }) {
      Flex({ wrap: FlexWrap.Wrap,
        space: { main: LengthMetrics.vp(Space.s16), cross: LengthMetrics.vp(Space.s8) },
        alignItems: ItemAlign.Center }) {
        this.metric('已选', this.discover.batchSelectedCount, Palette.fontPrimary, 'batch-metric-selected')
        this.metric('可加入', this.discover.batchEligibleCount, Palette.brand, 'batch-metric-eligible')
        if (this.discover.batchSkippedCount > 0) {
          this.metric('跳过', this.discover.batchSkippedCount, Palette.warning, 'batch-metric-skipped')
        }
        this.modeChip()
      }
      .width('100%')

      if (this.discover.batchResolving) {
        Row({ space: Space.s8 }) {
          LoadingProgress().width(16).height(16).color(Palette.brand)
          Text('正在解析 ' + this.discover.batchGroups.filter((group: BatchPageGroup): boolean =>
            group.status === 'ready' || group.status === 'failed').length.toString()
            + '/' + this.discover.batchGroups.length.toString() + ' 个网页…')
            .fontSize(Font.caption)
            .lineHeight(Font.captionLine)
            .fontColor(Palette.fontSecondary)
            .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }

      if (this.discover.batchReviewExcluded.length > 0) {
        Text(this.discover.batchReviewExcluded)
          .fontSize(Font.caption)
          .lineHeight(Font.captionLine)
          .fontColor(Palette.warning)
          .width('100%')
      }

      if (this.discover.batchSkippedCount > 0) {
        Text('有 ' + this.discover.batchSkippedCount.toString() + ' 张已下载或重复，将跳过')
          .fontSize(Font.caption)
          .lineHeight(Font.captionLine)
          .fontColor(Palette.warning)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Space.s12)
    .backgroundColor(Palette.card)
    .borderRadius(Radius.r12)
  }

  @Builder
  private reviewExportCard() {
    Column({ space: Space.s8 }) {
      if (ResponsiveLayout.stackedDetails(ScreenMetrics.width(), SCREEN_INSETS.fontScale)) {
        Column({ space: Space.s8 }) {
          Text('文件命名').fontSize(Font.body).fontColor(Palette.fontPrimary)
          SettingSelect({ options: NAME_OPTIONS, selectedIndex: NAME_IDS.indexOf(this.discover.nameMode),
            label: NAME_LABELS[NAME_IDS.indexOf(this.discover.nameMode)],
            onPick: (index: number): void => { this.discover.nameMode = NAME_IDS[index]; } })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      } else {
        Row({ space: Space.s8 }) {
          Text('文件命名').fontSize(Font.body).fontColor(Palette.fontPrimary).layoutWeight(1)
          SettingSelect({ options: NAME_OPTIONS, selectedIndex: NAME_IDS.indexOf(this.discover.nameMode),
            label: NAME_LABELS[NAME_IDS.indexOf(this.discover.nameMode)],
            onPick: (index: number): void => { this.discover.nameMode = NAME_IDS[index]; } })
        }
        .width('100%')
      }
      Row({ space: Space.s8 }) {
        Text('保存方式').fontSize(Font.body).fontColor(Palette.fontPrimary).layoutWeight(1)
        Text(this.discover.batchModeLabel)
          .fontSize(Font.aux)
          .fontColor(Palette.fontSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')
      Text('返回编辑可切换保存方式')
        .fontSize(Font.caption)
        .lineHeight(Font.captionLine)
        .fontColor(Palette.fontTertiary)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Space.s12)
    .backgroundColor(Palette.card)
    .borderRadius(Radius.r12)
  }

  @Builder
  private reviewContent() {
    List({ space: Space.s12 }) {
      ListItem() { this.reviewSummaryCard() }
      ListItem() { this.reviewExportCard() }
      ListItem() {
        SectionHead({
          heading: '来源',
          meta: this.discover.batchGroups.length.toString() + ' 组 · '
            + this.discover.batchSelectedCount.toString() + ' 张'
        })
      }
      ForEach(this.discover.batchGroups, (group: BatchPageGroup) => {
        ListItem() {
          BatchSourceCard({
            group: group,
            contentWidth: this.contentWidth(),
            previewNames: this.discover.batchNamePreview(group),
            busy: this.discover.batchResolving,
            onToggle: (groupId: string, uid: string): void => {
              this.discover.toggleBatchPicture(groupId, uid);
            },
            onSelectAll: (item: BatchPageGroup): void => { this.discover.selectBatchGroup(item); },
            onPreview: (picture: PictureItem, referer: string): void => { this.onPreview(picture, referer); },
            onRetry: (item: BatchPageGroup): void => { this.discover.retryBatchPage(item); },
            onOpenPage: (item: BatchPageGroup): void => { this.discover.openBatchPage(item); },
            onImportDirect: (item: BatchPageGroup): void => { this.discover.importPendingAsDirect(item); }
          })
        }
      }, (group: BatchPageGroup): string =>
        group.id + '|' + group.pictures.length.toString() + '|' + group.status)
    }
    .width('100%')
    .height('100%')
    .padding({ left: this.sideLeft(), right: this.sideRight(), bottom: Space.s12 })
    .scrollBar(BarState.Auto)
    .edgeEffect(EdgeEffect.Spring)
    .id('batch-source-groups')
  }

  // ------------------------------------------------------------------ 预览

  build() {
    this.batchPage()
  }
}

/** Full-screen preview of one image in a batch review. */
@ComponentV2
export struct BatchPreview {
  @Require @Param picture: PictureItem;
  @Require @Param referer: string;
  @Event onClose: () => void = (): void => {};

  private orientation: PreviewOrientation = new PreviewOrientation();
  private immersiveActive: boolean = false;

  aboutToAppear(): void {
    if (this.immersiveActive) { return; }
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.orientation.enter(context);
    SystemBars.enter('batch-preview', context);
    this.immersiveActive = true;
  }

  aboutToDisappear(): void {
    if (!this.immersiveActive) { return; }
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.orientation.leave();
    SystemBars.leave('batch-preview', context);
    this.immersiveActive = false;
  }

  build() {
    Column({ space: Space.s8 }) {
      Row({ space: Space.s8 }) {
        IconButton({ glyph: 'close', diameter: 40, plain: true, glyphSize: 22,
          tone: Palette.white, accessibilityLabel: '关闭预览',
          onAction: (): void => { this.onClose(); } })
        Text(this.picture.name)
          .fontSize(Font.body)
          .lineHeight(Font.bodyLine)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.white)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        PictureSelectionButton({ selected: this.picture.selected, diameter: 36,
          unselectedTone: Palette.white,
          onAction: (): void => { this.picture.selected = !this.picture.selected; } })
      }
      .width('100%')

      Thumb({ src: this.picture.url, referer: this.referer, fit: ImageFit.Contain,
        fallbackText: '预览失败，可返回后重试或尝试下载' })
        .layoutWeight(1).width('100%')
    }
    .width('100%').height('100%').backgroundColor(Palette.viewerBg)
    .padding({
      top: ScreenMetrics.overlayTopInset(),
      bottom: SCREEN_INSETS.safeBottom + Space.s16,
      left: Space.s16, right: Space.s16
    })
  }
}
