/** Adapted from TwoFactor/common/components/AppMenu: one native bindMenu renderer. */
import { ScreenMetrics } from '../theme/Metrics';
import { MenuItemSpec, MenuSpec } from './MenuSpec';
import { Glyph } from './Icons';
import { Control, Font, Palette, Radius, Space } from '../theme/Tokens';

@Builder
function MenuRow(item: MenuItemSpec) {
  Stack() {
    Row({ space: Space.s8 }) {
      if (item.icon.length > 0) {
        Glyph({ glyph: item.icon, glyphSize: 20,
          glyphTone: item.danger ? Palette.warning : Palette.brand })
      }
      Text(item.label)
        .fontSize(Font.body)
        .fontColor(item.danger ? Palette.warning : Palette.fontPrimary)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: Space.s12, right: Space.s12 })
    .alignItems(VerticalAlign.Center)
    .borderRadius(Radius.r12)
  }
  .width('100%').constraintSize({ minHeight: Control.row })
  .padding({ top: Space.s12, bottom: Space.s12 })
  .opacity(item.enabled ? 1 : 0.4)
  .accessibilityText(item.label)
  .onClick((): void => { if (item.enabled) { item.action(); } })
}

@Builder
export function AppMenu(spec: MenuSpec) {
  Menu() {
    ForEach(spec.items, (item: MenuItemSpec) => {
      MenuItem(MenuRow(item))
        .enabled(item.enabled)
    }, (item: MenuItemSpec) => item.id)
  }
  .width(Math.min(spec.width, ScreenMetrics.overlayWidth()))
  .radius(Radius.r16)
}
