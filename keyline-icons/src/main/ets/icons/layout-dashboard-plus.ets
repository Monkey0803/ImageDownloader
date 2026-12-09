import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: layout-dashboard-plus. */
@ComponentV2
export struct LayoutDashboardPlusIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M4 3L9 3C9.55228 3 10 3.44772 10 4L10 11C10 11.55228 9.55228 12 9 12L4 12C3.44772 12 3 11.55228 3 11L3 4C3 3.44772 3.44772 3 4 3ZM4 16L9 16C9.55228 16 10 16.44772 10 17L10 20C10 20.55228 9.55228 21 9 21L4 21C3.44772 21 3 20.55228 3 20L3 17C3 16.44772 3.44772 16 4 16ZM15 12L20 12C20.55228 12 21 12.44772 21 13L21 20C21 20.55228 20.55228 21 20 21L15 21C14.44772 21 14 20.55228 14 20L14 13C14 12.44772 14.44772 12 15 12ZM17.5 3L17.5 8M15 5.5L20 5.5\"/>\n</svg>\n";

  private dataUri(): string {
    let resolvedColor: string = '#000000';
    try {
      resolvedColor = ColorMetrics.resourceColor(this.iconColor).color;
    } catch (error) {
      resolvedColor = '#000000';
    }
    const colorSvg: string = this.svg.replace(/currentColor/g, resolvedColor);
    const bytes: Uint8Array = util.TextEncoder.create('utf-8').encodeInto(colorSvg);
    const encoded: string = new util.Base64Helper().encodeToStringSync(bytes);
    return 'data:image/svg+xml;base64,' + encoded;
  }

  build() {
    Stack() {
      Image(this.dataUri())
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
    }
    .width(this.iconSize)
    .height(this.iconSize)
  }
}
