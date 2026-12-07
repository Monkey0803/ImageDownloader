import { PictureSelectionButton } from '../Widgets';
import { LengthMetrics } from '@kit.ArkUI';
import { PictureItem } from '../../model/Models';
import { WeiboLivePhotos } from '../../service/WeiboLivePhotos';
import { DiscoverViewModel } from '../../viewmodel/DiscoverViewModel';
import { DeviceViewModel } from '../../viewmodel/DeviceViewModel';
import { SettingsViewModel } from '../../viewmodel/SettingsViewModel';
import { Font, Layout, Palette, Radius, Space } from '../../theme/Tokens';
import { ScreenMetrics } from '../../theme/Metrics';
import { Glyph } from '../Icons';
import { AppSearch } from '../AppSearch';
import { AppSheet } from '../AppSheet';
import { SelectTile } from '../Cards';
import { IconButton, PersistentNotice, PillButton, SettingSelect } from '../Widgets';
import { AppSegmentButton, segmentCapsuleWidth } from '../AppSegmentButton';
import { SCREEN_INSETS } from '../../theme/Metrics';
import { DiscoverFlowRow } from '../../viewmodel/DiscoverFlowRows';
import { PICTURE_QUALITIES } from '../../model/SettingsOptions';

const FILTER_FORMATS: string[] = ['', 'jpg', 'png', 'gif', 'webp', 'other'];
const FILTER_LABELS: string[] = ['全部格式', 'JPEG', 'PNG', 'GIF', 'WebP', '其他'];
const FILTER_OPTIONS: SelectOption[] = FILTER_LABELS.map((label: string): SelectOption => ({ value: label }));
const QUICK_IDS: string[] = ['', 'large', 'landscape', 'portrait'];
const QUICK_LABELS: string[] = ['全部', '大图', '横图', '竖图'];
const SORT_IDS: string[] = ['page', 'name', 'size'];
const SORT_LABELS: string[] = ['页面顺序', '名称', '尺寸'];
const SORT_OPTIONS: SelectOption[] = SORT_LABELS.map((label: string): SelectOption => ({ value: label }));
const NAME_IDS: string[] = ['original', 'numbered'];
const NAME_LABELS: string[] = ['原文件名', '网页标题＋序号'];
const NAME_OPTIONS: SelectOption[] = NAME_LABELS.map((label: string): SelectOption => ({ value: label }));

/**
 * 「发现」页：浏览扫描为首页；结果网格在 HDS 目的地中挂载。
 *
 * 从 Index 的 `discoverScreen()` / `browserCard()` 两个 @Builder 搬过来，只把状态来源从
 * 「页面自己的字段」换成三个 ViewModel：
 * - `discover`：地址、扫描结果、选中计数、扫描中、模式；
 * - `settings`：只有一处用 —— 扫描时要读「下载图片质量」当前档位；
 * - `device`：左手握持时镜像结果区的选择操作。
 *
 * 安全区高度直接读 `SCREEN_INSETS` 单例（EntryAbility 写入，字段是 `@Trace`），不再层层透传；
 * 迁移前这里是 `@StorageProp` —— V2 里它非法（报 10905339）。
 * 浏览 Web 只挂在根栏目，不在结果目的地重复创建控制器，返回时仍保留已加载网页。
 */
@ComponentV2
export struct DiscoverScreen {
  @Require @Param discover: DiscoverViewModel;
  @Require @Param settings: SettingsViewModel;
  @Require @Param device: DeviceViewModel;
  @Param browserOpen: boolean = false;
  @Param page: string = 'browser';
  @Param filtersOpen: boolean = false;
  @Param completionNotice: string = '';
  @Event onNoticeAction: () => void = (): void => {};
  @Event onNoticeDismiss: () => void = (): void => {};
  @Event onShowResults: () => void = (): void => {};
  @Event onOpenPreview: (uid: string) => void = (uid: string): void => {};
  @Event onOpenQuickPreview: (uid: string) => void = (uid: string): void => {};
  @Event onFiltersDismiss: () => void = (): void => {};
  @Local private quickImageUrl: string = '';
  @Local private filterInputFocused: boolean = false;
  private filterScroller: Scroller = new Scroller();
  private quickMenuResult: WebContextMenuResult | undefined = undefined;

  private revealFilterInput(): void {
    setTimeout((): void => {
      if (this.filtersOpen && this.filterInputFocused) { this.filterScroller.scrollEdge(Edge.Bottom); }
    }, 0);
  }

  private dismissFilters(): void {
    this.filterInputFocused = false;
    this.onFiltersDismiss();
  }

  @Monitor('browserOpen')
  private onBrowserOpenChanged(monitor: IMonitor): void {
    if (!this.browserOpen) {
      this.getUIContext().getFocusController().clearFocus();
    }
  }

  // 安全区改读 V2 单例：@StorageProp 在 @ComponentV2 里非法（报 10905339）。

  @Builder
  private browserToolbar() {
    Scroll() {
    Row({ space: Space.s8 }) {
      IconButton({ glyph: 'chevronRight', glyphSize: 18, plain: true,
        accessibilityLabel: '返回上一页',
        onAction: (): void => { this.discover.navigateBack(); }
      }).rotate({ angle: 180 })
      IconButton({ glyph: 'chevronRight', glyphSize: 18, plain: true,
        accessibilityLabel: '前进到下一页',
        onAction: (): void => { this.discover.navigateForward(); }
      })
      IconButton({ glyph: 'refresh', glyphSize: 18, plain: true,
        accessibilityLabel: '重新加载当前网页',
        onAction: (): void => { this.discover.reload(); }
      })
      IconButton({ glyph: 'scan', glyphSize: 18, plain: true,
        accessibilityLabel: '重新扫描图片',
        onAction: (): void => { this.discover.scan(this.settings.pictureQuality,
          this.discover.needsQualityRescan(this.settings.pictureQuality)); }
      })
      IconButton({ glyph: 'bookmark', glyphSize: 18, plain: true,
        accessibilityLabel: '收藏与历史',
        onAction: (): void => { this.discover.browserPanel = 'history'; }
      })
      IconButton({ glyph: 'list', glyphSize: 18, plain: true,
        accessibilityLabel: '批量链接',
        onAction: (): void => {
          this.discover.setBatchPanel(true);
        }
      }).id('batch-link-entry')
    }
    }
    .width('100%')
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
  }

  private closeQuickMenu(): void {
    if (this.quickMenuResult !== undefined) { this.quickMenuResult.closeContextMenu(); }
    this.quickMenuResult = undefined;
    this.quickImageUrl = '';
  }

  @Builder
  private expansionControls() {
    if (this.discover.canExpand() || this.discover.expanding) {
      Column({ space: Space.s4 }) {
        PillButton({ label: this.discover.expanding ? '停止加载' : '加载更多图片',
          variant: this.discover.expanding ? 'tonal' : 'ghost', small: true,
          onAction: (): void => {
            if (this.discover.expanding) { this.discover.stopExpansion(); }
            else { this.discover.loadMore(this.settings.pictureQuality); }
          } })
        if (this.discover.expansionMessage.length > 0) {
          Text(this.discover.expansionMessage).fontSize(Font.caption).fontColor(Palette.fontSecondary)
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  private loginNotice() {
    Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center,
      space: { main: LengthMetrics.vp(Space.s8), cross: LengthMetrics.vp(Space.s8) } }) {
      Glyph({ glyph: 'shield', glyphSize: 16, glyphTone: Palette.warning, glyphWeight: 1.8 })
      Text('此网站需要登录或验证后才能取图')
        .fontSize(Font.aux)
        .lineHeight(Font.auxLine)
        .fontColor(Palette.fontPrimary)
        .layoutWeight(1)
        .constraintSize({ minWidth: 160 })
      PillButton({
        label: '重新检查', small: true, variant: 'tonal',
        onAction: (): void => { this.discover.rescanAfterLogin(this.settings.pictureQuality); }
      })
    }
    .width('100%')
    .padding(Space.s12)
    .backgroundColor(Palette.chipWarnBg)
    .borderRadius(Radius.r8)
  }

  @Builder
  private browserView() {
    Column({ space: Space.s8 }) {
      this.browserToolbar()
      if (this.discover.loginWall) { this.loginNotice() }
      this.expansionControls()

      Stack({ alignContent: Alignment.Bottom }) {
        Web({ src: 'about:blank', controller: this.discover.browserController() })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .width('100%')
          .height('100%')
          .backgroundColor(Palette.card)
          .onPageBegin((): void => { this.closeQuickMenu(); this.discover.navigationStarted(); })
          .onContextMenuShow((event: OnContextMenuShowEvent): boolean => {
            if (!event.param.existsImageContents()) { return false; }
            const url: string = event.param.getSourceUrl() ?? '';
            if (!url.startsWith('https://') && !url.startsWith('http://')) { return false; }
            this.closeQuickMenu();
            this.quickImageUrl = url;
            this.quickMenuResult = event.result;
            return true;
          })
          .onPageEnd((): void => {
            this.discover.browserPageEnded(this.settings.pictureQuality);
          })
          .onErrorReceive((event: OnErrorReceiveEvent): void => {
            if (event.request.isMainFrame()) {
              this.discover.navigationFailed(event.error.getErrorInfo());
            }
          })
        if (this.quickImageUrl.length > 0) {
          Column({ space: Space.s8 }) {
            Text('当前网页图片').fontSize(Font.caption).fontColor(Palette.fontSecondary)
            Row({ space: Space.s8 }) {
              PillButton({ label: '预览图片', variant: 'tonal', small: true,
                onAction: (): void => {
                  const url: string = this.quickImageUrl;
                  this.closeQuickMenu();
                  const item: PictureItem = this.discover.prepareQuickImage(url);
                  this.onOpenQuickPreview(item.uid);
                } })
              PillButton({ label: '下载这张', variant: 'primary', small: true,
                onAction: (): void => {
                  const url: string = this.quickImageUrl;
                  this.closeQuickMenu();
                  this.discover.downloadQuickImage(url);
                } })
              IconButton({ glyph: 'close', diameter: 36, plain: true,
                accessibilityLabel: '关闭图片快捷菜单',
                onAction: (): void => { this.closeQuickMenu(); } })
            }.width('100%')
          }
          .width('100%')
          .padding(Space.s12)
          .backgroundColor(Palette.card)
          .borderRadius(Radius.r8)
        }
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor(Palette.card)
      .borderRadius(Radius.r8)
      .clip(true)

      if (this.discover.browserProblem.length > 0) {
        Text('网页加载失败：' + this.discover.browserProblem)
          .fontSize(Font.caption).fontColor(Palette.warning)
      }

      PillButton({
        label: this.discover.scanning
          ? '正在扫描… 已找到 ' + this.discover.pictures.length.toString() + ' 张'
          : '查看图片 · ' + this.discover.pictures.length.toString() + ' 张',
        icon: 'image', variant: 'primary',
        onAction: this.onShowResults
      })
    }
    .width('100%')
    .height('100%')
    .padding({
      left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight),
      top: ScreenMetrics.topInsetForDiscover(SCREEN_INSETS.safeTop),
      bottom: SCREEN_INSETS.contentBottomInsetVp + Space.s12
    })
    .backgroundColor(Palette.bg)
  }

  @Builder
  private resultTile(row: DiscoverFlowRow) {
    if (row.picture !== undefined) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        SelectTile({
          picture: row.picture,
          thumbnailSource: this.discover.gridThumbnailSource(row.picture),
          sourcePage: WeiboLivePhotos.isWeibo(this.discover.pageUrl) ? this.discover.pageUrl : '',
          index: row.index,
          downloadState: this.discover.downloadState(row.picture),
          onOpen: (uid: string): void => { this.onOpenPreview(uid); },
          onDimensions: (url: string, width: number, height: number): void => {
            if (row.picture !== undefined) {
              this.discover.recordDimensions(row.picture.uid, url, width, height);
            }
          },
          onThumbnail: (uid: string, url: string, uri: string): void => {
            this.discover.rememberThumbnail(uid, url, uri);
          }
        })
        PictureSelectionButton({ selected: row.picture.selected, diameter: 36,
          onAction: (): void => {
            if (row.picture !== undefined) { this.discover.togglePicture(row.picture.uid); }
          } })
          .margin({ right: Space.s4, bottom: Space.s4 })
      }
      .width('100%')
    }
  }

  @Builder
  private emptyResult() {
    Text('没有符合筛选条件的图片，请调整条件或清除筛选。')
      .fontSize(Font.aux)
      .lineHeight(Font.subtitleLine)
      .fontColor(Palette.fontTertiary)
      .textAlign(TextAlign.Start)
      .width('100%')
      .padding({ top: Space.s24, bottom: Space.s24 })
  }

  @Builder
  private quickFilters() {
    AppSegmentButton({
      labels: QUICK_LABELS,
      selectedIndex: Math.max(0, QUICK_IDS.indexOf(this.discover.quickFilter)),
      config: { dense: true, width: segmentCapsuleWidth(QUICK_LABELS, Font.aux, Space.s12) },
      onSelectedIndexChange: (index: number): void => {
        this.discover.quickFilter = QUICK_IDS[index];
      }
    })
  }

  @Builder
  private filterPanel() {
    Column({ space: Space.s8 }) {
      Row({ space: Space.s8 }) {
        Text('排序').fontSize(Font.aux).fontColor(Palette.fontSecondary).layoutWeight(1)
        SettingSelect({ options: SORT_OPTIONS, selectedIndex: SORT_IDS.indexOf(this.discover.sortOrder),
          label: SORT_LABELS[SORT_IDS.indexOf(this.discover.sortOrder)],
          onPick: (index: number): void => { this.discover.sortOrder = SORT_IDS[index]; } })
      }.width('100%')
      PillButton({ label: this.discover.onlyNew ? '只看未下载 ✓' : '只看未下载', small: true,
        variant: this.discover.onlyNew ? 'primary' : 'ghost',
        onAction: (): void => { this.discover.onlyNew = !this.discover.onlyNew; } })
      Row({ space: Space.s8 }) {
        Text('格式').fontSize(Font.aux).fontColor(Palette.fontSecondary).layoutWeight(1)
        SettingSelect({
          options: FILTER_OPTIONS,
          selectedIndex: FILTER_FORMATS.indexOf(this.discover.filterFormat),
          label: FILTER_LABELS[FILTER_FORMATS.indexOf(this.discover.filterFormat)],
          onPick: (index: number): void => {
            this.discover.filterFormat = FILTER_FORMATS[index];
          }
        })
      }.width('100%')
      Row({ space: Space.s8 }) {
        Column({ space: Space.s4 }) {
          Text('最小宽（px）').fontSize(Font.caption).fontColor(Palette.fontSecondary)
          TextInput({ placeholder: '不限', text: this.discover.filterWidth })
            .type(InputType.Number).fontSize(Font.body).fontColor(Palette.fontPrimary)
            .height(ScreenMetrics.fieldHeight())
            .backgroundColor(Palette.cardSunken).borderRadius(Radius.r8)
            .onChange((value: string): void => {
              this.discover.filterWidth = value.replace(/[^0-9]/g, '');
            })
            .onFocus((): void => {
              this.filterInputFocused = true;
              this.revealFilterInput();
            })
            .onBlur((): void => { this.filterInputFocused = false; })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Column({ space: Space.s4 }) {
          Text('最小高（px）').fontSize(Font.caption).fontColor(Palette.fontSecondary)
          TextInput({ placeholder: '不限', text: this.discover.filterHeight })
            .type(InputType.Number).fontSize(Font.body).fontColor(Palette.fontPrimary)
            .height(ScreenMetrics.fieldHeight())
            .backgroundColor(Palette.cardSunken).borderRadius(Radius.r8)
            .onChange((value: string): void => {
              this.discover.filterHeight = value.replace(/[^0-9]/g, '');
            })
            .onFocus((): void => {
              this.filterInputFocused = true;
              this.revealFilterInput();
            })
            .onBlur((): void => { this.filterInputFocused = false; })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%')
      Text('尺寸未知的图片仍显示').fontSize(Font.caption).fontColor(Palette.fontTertiary)
      Text('来源 URL').fontSize(Font.caption).fontColor(Palette.fontSecondary)
      AppSearch({ placeholder: '筛选来源 URL', text: this.discover.filterUrl,
        onSearchFocus: (): void => {
          this.filterInputFocused = true;
          this.revealFilterInput();
        },
        onSearchBlur: (): void => { this.filterInputFocused = false; },
        onChange: (value: string): void => { this.discover.filterUrl = value; } })
    }
    .width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private filterSheetContent() {
    Column({ space: Space.s8 }) {
      Row({ space: Space.s8 }) {
        Text('更多筛选').fontSize(Font.hero).lineHeight(Font.heroLine)
          .fontWeight(FontWeight.Medium).fontColor(Palette.fontPrimary).layoutWeight(1)
        IconButton({ glyph: 'close', diameter: 36, plain: true,
          accessibilityLabel: '关闭更多筛选', onAction: (): void => { this.dismissFilters(); } })
      }.width('100%')
      List({ scroller: this.filterScroller }) {
        ListItem() {
          Column({ space: Space.s16 }) {
            Column({ space: Space.s8 }) {
              Text('取图与命名').fontSize(Font.sectionTitle).lineHeight(Font.sectionLine)
                .fontWeight(FontWeight.Medium).fontColor(Palette.fontPrimary)
              Row({ space: Space.s8 }) {
                Text('取图方式').fontSize(Font.aux).fontColor(Palette.fontSecondary).layoutWeight(1)
                SettingSelect({ options: PICTURE_QUALITIES.selectOptions(),
                  selectedIndex: this.settings.qualityIndex(), label: this.settings.qualityLabel(),
                  onPick: (index: number): void => { this.settings.pickPictureQuality(index); } })
              }.width('100%')
              if (this.discover.selectedTotal > 0) {
                Row({ space: Space.s8 }) {
                  Text('文件命名').fontSize(Font.aux).fontColor(Palette.fontSecondary).layoutWeight(1)
                  SettingSelect({ options: NAME_OPTIONS, selectedIndex: NAME_IDS.indexOf(this.discover.nameMode),
                    label: NAME_LABELS[NAME_IDS.indexOf(this.discover.nameMode)],
                    onPick: (index: number): void => { this.discover.nameMode = NAME_IDS[index]; } })
                }.width('100%')
                if (this.discover.eligibleSelectedCount() > 0) {
                  Text('预计文件名：' + this.discover.namePreview().slice(0, 3).join('、')
                    + (this.discover.eligibleSelectedCount() > 3 ? '…' : ''))
                    .fontSize(Font.caption).fontColor(Palette.fontTertiary).maxLines(2).width('100%')
                }
              }
            }.width('100%').alignItems(HorizontalAlign.Start)
            Column({ space: Space.s8 }) {
              Text('结果筛选').fontSize(Font.sectionTitle).lineHeight(Font.sectionLine)
                .fontWeight(FontWeight.Medium).fontColor(Palette.fontPrimary)
              this.filterPanel()
              if (this.discover.canExpand() && !this.discover.expanding) { this.expansionControls() }
              if (this.discover.hasFilters()) {
                PillButton({ label: '清除筛选', small: true, variant: 'ghost',
                  onAction: (): void => { this.discover.clearFilters(); } })
              }
            }.width('100%').alignItems(HorizontalAlign.Start)
          }
          .width('100%').alignItems(HorizontalAlign.Start)
          // List 的滚动条绘制在右边缘，内容需留出独立空间，避免压住 Select 箭头。
          .padding({ right: Space.s16,
            bottom: SCREEN_INSETS.safeBottom + Space.s12
              + (this.filterInputFocused ? ScreenMetrics.searchHeight() + Space.s16 : 0) })
        }.width('100%')
      }.width('100%').layoutWeight(1).scrollBar(BarState.Auto)
        .onAreaChange((previous: Area, next: Area): void => {
          if (this.filterInputFocused && Number(next.height) < Number(previous.height)) {
            this.revealFilterInput();
          }
        })
    }
    .width('100%').height('100%').alignItems(HorizontalAlign.Start)
    .padding({ left: Space.s16, right: Space.s16, top: Space.s16 })
  }

  /** 正文只保留选择与快速分类；高级选项由标题栏打开 AppSheet。 */
  @Builder
  private resultHeader() {
    Column({ space: Space.s8 }) {
      if (this.discover.needsQualityRescan(this.settings.pictureQuality)) {
        Column({ space: Space.s8 }) {
          Text('取图方式已改为「' + this.settings.qualityLabel() + '」，当前结果仍按旧方式显示。')
            .fontSize(Font.aux).fontColor(Palette.fontSecondary).width('100%')
          PillButton({ label: '重新扫描以应用', variant: 'tonal', small: true,
            active: !this.discover.scanning,
            onAction: (): void => { this.discover.scan(this.settings.pictureQuality, true); } })
        }.width('100%').alignItems(HorizontalAlign.Start)
      }
      if (this.discover.selectedTotal > 0 && (this.discover.selectionOnly
        || this.discover.hiddenSelectedCount > 0
        || this.discover.selectedTotal < this.discover.visiblePictures.length)) {
        Row({ space: Space.s8 }) {
          if (this.discover.hiddenSelectedCount > 0) {
            Text('已选 ' + this.discover.selectedTotal.toString() + ' 张，其中 '
              + this.discover.hiddenSelectedCount.toString() + ' 张不在当前结果')
              .fontSize(Font.caption).fontColor(Palette.fontSecondary).layoutWeight(1)
          } else {
            Text(this.discover.selectionOnly ? '仅看已选' : '已选 ' + this.discover.selectedTotal.toString() + ' 张')
              .fontSize(Font.caption).fontColor(Palette.fontSecondary).layoutWeight(1)
          }
          PillButton({ label: this.discover.selectionOnly ? '查看全部图片' : '查看已选',
            variant: 'ghost', small: true,
            onAction: (): void => {
              if (this.discover.selectionOnly) { this.discover.clearFilters(); }
              else { this.discover.showSelected(); }
            } })
        }.width('100%')
      }

      if (this.completionNotice.length > 0) {
        Column() {
          PersistentNotice({ text: this.completionNotice, actionLabel: '查看', inline: true,
            onAction: this.onNoticeAction, onDismiss: this.onNoticeDismiss })
        }.width('100%')
      }

      this.quickFilters()
      if (this.discover.hasFilters()) {
        Row({ space: Space.s8 }) {
          Text('已筛选 · ' + this.discover.visiblePictures.length.toString() + ' 张')
            .fontSize(Font.caption).fontColor(Palette.fontSecondary).layoutWeight(1)
          PillButton({ label: '清除', variant: 'ghost', small: true,
            onAction: (): void => { this.discover.clearFilters(); } })
        }.width('100%')
      }

      if (this.discover.expanding) {
        this.expansionControls()
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ bottom: Space.s8 })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.page === 'results') {
        WaterFlow({ scroller: this.discover.scrollController(),
        layoutMode: WaterFlowLayoutMode.SLIDING_WINDOW, sections: this.discover.flowSections }) {
        LazyForEach(this.discover.flowRows, (row: DiscoverFlowRow) => {
          FlowItem() {
            if (row.kind === 'header') {
              this.resultHeader()
            } else if (row.kind === 'image') {
              this.resultTile(row)
            } else {
              this.emptyResult()
            }
          }.width('100%')
        }, (row: DiscoverFlowRow) => row.key)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .contentStartOffset(ScreenMetrics.topInsetForDestination())
      .contentEndOffset(ScreenMetrics.resultsBottomInset(SCREEN_INSETS.safeBottom,
        this.discover.selectedTotal > 0 && !this.device.peeking, this.device.gripChipVisible()))
      .padding({
        left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
        right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight)
      })
      .focusable(true)
      .defaultFocus(true)
      .onScrollIndex((first: number, last: number): void => { this.discover.noteVisibleIndex(first); })
      .onDidScroll((): void => {
        this.discover.markScrolled();
      })
      }

      if (this.page === 'browser') {
        Column() {
          this.browserView()
        }
        .width('100%')
        .height('100%')
      }

      if (this.page === 'results') {
        AppSheet({ visible: this.filtersOpen && !this.device.peeking
          && this.discover.reviewKind.length === 0,
          initialSize: SheetSize.MEDIUM, scrollSizeMode: ScrollSizeMode.CONTINUOUS,
          keyboardAvoidMode: SheetKeyboardAvoidMode.TRANSLATE_AND_RESIZE,
          onDismiss: (): void => { this.dismissFilters(); } }) {
          this.filterSheetContent()
        }
      }

    }
    .width('100%')
    .height('100%')
    .onSizeChange((oldSize: SizeOptions, nextSize: SizeOptions): void => {
      this.discover.setLayoutWidth(Number(nextSize.width));
    })
  }
}
