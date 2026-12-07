import { Control, Font, Palette, Radius, Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { PreviewNavigation } from '../util/PreviewNavigation';
import { IconButton, PillButton } from './Widgets';
import { PreviewButton } from './PreviewChrome';
import { Thumb } from './Thumb';

export interface PreviewThumbnail {
  id: string;
  src: string;
  name: string;
  localPath?: string;
  referer?: string;
}

class ThumbnailDataSource implements IDataSource {
  private items: PreviewThumbnail[] = [];
  private listeners: DataChangeListener[] = [];
  totalCount(): number { return this.items.length; }
  getData(index: number): PreviewThumbnail { return this.items[index]; }
  registerDataChangeListener(listener: DataChangeListener): void {
    if (!this.listeners.includes(listener)) { this.listeners.push(listener); }
  }
  unregisterDataChangeListener(listener: DataChangeListener): void {
    this.listeners = this.listeners.filter((value: DataChangeListener): boolean => value !== listener);
  }
  replace(items: PreviewThumbnail[]): void {
    this.items = items;
    this.listeners.forEach((listener: DataChangeListener): void => { listener.onDataReloaded(); });
  }
}

/** Open on demand: thumbnails do not request or decode while the strip is closed. */
@ComponentV2
export struct PreviewStrip {
  @Require @Param items: PreviewThumbnail[];
  @Require @Param currentIndex: number;
  @Param allCount: number = 0;
  @Param selectedCount: number = 0;
  @Param selectedOnly: boolean = false;
  @Param showBrowseScope: boolean = false;
  @Event onJump: (index: number) => void = (): void => {};
  @Event onScopeChange: (selected: boolean) => void = (): void => {};
  @Event onClose: () => void = (): void => {};
  private dataSource: ThumbnailDataSource = new ThumbnailDataSource();
  aboutToAppear(): void { this.dataSource.replace(this.items); }
  @Monitor('items')
  private onItemsChanged(monitor: IMonitor): void { this.dataSource.replace(this.items); }
  @Local private pageDraft: string = '';
  @Local private invalidPage: boolean = false;

  private jump(): void {
    const index: number = PreviewNavigation.jump(this.pageDraft, this.items.length);
    this.invalidPage = index < 0;
    if (index >= 0) { this.onJump(index); }
  }

  build() {
    Column({ space: Space.s8 }) {
      if (this.showBrowseScope) {
        Scroll() {
        Row({ space: Space.s8 }) {
          Text('浏览范围').fontSize(Font.aux).fontColor('#B3FFFFFF')
          PreviewButton({ label: '全部 ' + this.allCount.toString(),
            variant: this.selectedOnly ? 'tonal' : 'primary',
            onAction: (): void => { this.onScopeChange(false); } })
          PreviewButton({ label: '已选 ' + this.selectedCount.toString(),
            variant: this.selectedOnly ? 'primary' : 'tonal',
            onAction: (): void => { this.onScopeChange(true); } })
        }
        }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
      }
      Row({ space: Space.s8 }) {
        Text('跳转到').fontSize(Font.aux).fontColor(Palette.white).layoutWeight(1)
        IconButton({ glyph: 'close', plain: true, tone: Palette.white,
          accessibilityLabel: '收起缩略图', onAction: this.onClose })
      }.width('100%')
      Row({ space: Space.s8 }) {
        TextInput({ text: this.pageDraft, placeholder: '页码' })
          .type(InputType.Number).layoutWeight(1)
          .constraintSize({ minHeight: ScreenMetrics.fieldHeight() }).fontSize(Font.body)
          .fontColor(Palette.white).placeholderColor(Palette.previewSecondary)
          .backgroundColor(Palette.previewSurface).borderRadius(Radius.r12)
          .onChange((value: string): void => { this.pageDraft = value; this.invalidPage = false; })
          .onSubmit((): void => { this.jump(); })
        PreviewButton({ label: '跳转', onAction: (): void => { this.jump(); } })
      }.width('100%')
      if (this.invalidPage) {
        Text('请输入 1–' + this.items.length.toString() + ' 的页码')
          .fontSize(Font.aux).fontColor('#FFB4A9')
      }
      List({ space: Space.s8, initialIndex: Math.max(0, this.currentIndex - 1) }) {
        LazyForEach(this.dataSource, (item: PreviewThumbnail, index: number) => {
          ListItem() {
            Column({ space: Space.s4 }) {
              Thumb({ src: item.src, referer: item.referer ?? '', firstFramePath: item.localPath ?? '',
                label: '', fit: ImageFit.Contain, fallbackText: '图片' })
                .width(64).height(64).borderRadius(Radius.r6)
                .border({ width: index === this.currentIndex ? 2 : 0, color: '#0A59F7' })
              Text((index + 1).toString()).fontSize(Font.aux).fontColor(Palette.white)
            }.width(68)
            .accessibilityText('第 ' + (index + 1).toString() + ' 张，' + item.name)
            .accessibilitySelected(index === this.currentIndex)
            .onClick((): void => { this.onJump(index); })
          }
        }, (item: PreviewThumbnail) => item.id)
      }.listDirection(Axis.Horizontal).height(64 + Space.s4 + 20 * SCREEN_INSETS.fontScale + Space.s8).width('100%').scrollBar(BarState.Off)
    }.width('100%').padding(Space.s12).backgroundColor('#EE222222')
    .hitTestBehavior(HitTestMode.Default)
  }
}
