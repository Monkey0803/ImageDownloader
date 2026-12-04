import { DOWNLOAD_LOCATIONS } from '../../model/SettingsOptions';
import { DiscoverViewModel } from '../../viewmodel/DiscoverViewModel';
import { Font, Palette, Space } from '../../theme/Tokens';
import { ScreenMetrics } from '../../theme/Metrics';
import { AppSheet } from '../AppSheet';
import { PillButton, SettingSelect } from '../Widgets';

/** Every discovery download entry uses the same one-time destination review. */
@ComponentV2
export struct DownloadReview {
  @Require @Param discover: DiscoverViewModel;
  @Param active: boolean = true;

  private title(): string {
    if (this.discover.reviewKind === 'quick' || this.discover.reviewKind === 'inspected') {
      return this.discover.reviewAllowCompleted ? '重新下载图片' : '下载这张图片';
    }
    return '确认下载';
  }

  @Builder
  private content() {
    Scroll() {
      Column({ space: Space.s12 }) {
      Text(this.title()).fontSize(Font.body).fontWeight(FontWeight.Bold).fontColor(Palette.fontPrimary)
      if (this.discover.reviewKind === 'selection') {
        Text('已选 ' + this.discover.selectedTotal.toString() + ' 张 · 可加入 '
          + this.discover.reviewResult().added.toString() + ' 张 · 跳过 '
          + this.discover.reviewResult().skipped().toString() + ' 张')
          .fontSize(Font.aux).fontColor(Palette.fontSecondary)
        if (this.discover.hiddenSelectedCount > 0) {
          Text('含 ' + this.discover.hiddenSelectedCount.toString() + ' 张不在当前结果的已选图片。')
            .fontSize(Font.caption).fontColor(Palette.warning)
          PillButton({ label: '核对全部已选图片', variant: 'ghost', small: true,
            onAction: (): void => { this.discover.closeReview(); this.discover.showSelected(); } })
        }
      } else if (this.discover.reviewKind === 'batch') {
        Text(this.discover.batchReviewSummary).fontSize(Font.aux).fontColor(Palette.fontSecondary)
      } else if (this.discover.reviewKind === 'previewSelection') {
        Text('可加入 ' + this.discover.previewEligibleCount(this.discover.reviewIds).toString() + ' 张')
          .fontSize(Font.aux).fontColor(Palette.fontSecondary)
      } else {
        Text(this.discover.reviewPictureName).fontSize(Font.aux).fontColor(Palette.fontSecondary)
        Text(this.discover.reviewUrl).fontSize(Font.caption).fontColor(Palette.fontTertiary)
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      if (this.discover.reviewAllowCompleted) {
        Text('将新增一份下载，不覆盖已有文件。').fontSize(Font.caption).fontColor(Palette.fontSecondary)
      }
      Row({ space: Space.s8 }) {
        Text('本次保存位置').fontSize(Font.aux).fontColor(Palette.fontPrimary).layoutWeight(1)
        SettingSelect({
          options: DOWNLOAD_LOCATIONS.selectOptions(),
          selectedIndex: DOWNLOAD_LOCATIONS.index(this.discover.reviewLocation),
          label: this.discover.reviewLocationLabel(),
          revision: this.discover.reviewLocationRevision,
          onPick: (index: number): void => { this.discover.pickReviewLocation(index); }
        })
      }.width('100%')
      Text(this.discover.reviewDestinationLabel())
        .fontSize(Font.caption).fontColor(Palette.fontSecondary)
      Text('应用内始终保留原件；本次位置随任务固定，不会改变默认设置。')
        .fontSize(Font.caption).fontColor(Palette.fontTertiary)
      if (this.discover.reviewKind === 'selection' && this.discover.reviewResult().skipped() > 0) {
        Text('跳过：' + this.discover.skippedSummary()).fontSize(Font.caption)
          .fontColor(Palette.fontTertiary).maxLines(2)
        PillButton({ label: '查看已下载那张', variant: 'ghost', small: true,
          onAction: (): void => { this.discover.closeReview(); this.discover.locateSkipped(); } })
      }
      if (this.discover.reviewKind === 'selection') {
        if (this.discover.mode === 'zip' && this.discover.selectedLivePhotoCount() > 0) {
          Text('实况照片包将单独下载，不放入 ZIP。')
            .fontSize(Font.caption).fontColor(Palette.fontSecondary)
        }
        Text('预计文件名：' + (this.discover.namePreview().slice(0, 3).join('、') || '无可加入文件'))
          .fontSize(Font.caption).fontColor(Palette.fontTertiary).maxLines(3)
      }
      if (this.discover.reviewChanged) {
        Text('选择或任务状态已变化，请核对后再次确认。')
          .fontSize(Font.caption).fontColor(Palette.warning)
      }
      Row({ space: Space.s8 }) {
        PillButton({ label: '取消', variant: 'ghost', onAction: (): void => { this.discover.closeReview(); } })
        PillButton({ label: '确认加入任务', variant: 'primary',
          active: this.discover.reviewCanSubmit(),
          onAction: (): void => { this.discover.confirmReview(); } })
      }.width('100%')
      }.width('100%').alignItems(HorizontalAlign.Start).padding(Space.s16)
    }.width('100%').constraintSize({ maxHeight: ScreenMetrics.sheetHeight() * 0.9 })
  }

  build() {
    Column() {
      AppSheet({ visible: this.active && this.discover.reviewKind.length > 0, initialSize: SheetSize.FIT_CONTENT,
        useMaterial: false, onDismiss: (): void => { this.discover.closeReview(); } }) {
        this.content()
      }
    }.width(0).height(0)
  }
}
