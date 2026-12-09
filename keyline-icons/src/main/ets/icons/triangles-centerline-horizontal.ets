import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: triangles-centerline-horizontal. */
@ComponentV2
export struct TrianglesCenterlineHorizontalIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M22 12H2M11.7394 2.13L8.0416 7.61C7.9242 7.78 8.0693 8 8.3021 8H15.6979C15.9307 8 16.0758 7.78 15.9585 7.61L12.2606 2.13C12.1442 1.96 11.8558 1.96 11.7394 2.13ZM11.7394 21.87L8.0416 16.39C7.9242 16.22 8.0693 16 8.3021 16H15.6979C15.9307 16 16.0758 16.22 15.9585 16.39L12.2606 21.87C12.1442 22.04 11.8558 22.04 11.7394 21.87Z\"/>\n</svg>\n";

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
