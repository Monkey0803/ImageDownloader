import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: triangles-centerline-inward-horizontal. */
@ComponentV2
export struct TrianglesCenterlineInwardHorizontalIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M22 12H2M11.7394 7.87L8.0416 2.39C7.9242 2.22 8.0693 2 8.3021 2H15.6979C15.9307 2 16.0758 2.22 15.9585 2.39L12.2606 7.87C12.1442 8.04 11.8558 8.04 11.7394 7.87ZM11.7394 16.13L8.0416 21.61C7.9242 21.78 8.0693 22 8.3021 22H15.6979C15.9307 22 16.0758 21.78 15.9585 21.61L12.2606 16.13C12.1442 15.96 11.8558 15.96 11.7394 16.13Z\"/>\n</svg>\n";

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
