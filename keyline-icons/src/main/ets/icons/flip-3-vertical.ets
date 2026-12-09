import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: flip-3-vertical. */
@ComponentV2
export struct Flip3VerticalIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M5 22L5 2M2 19L5 22L8 19M2 5L5 2L8 5M13.7712 14L21 14C21.5523 14 22 14.4477 22 15L22 20.9981C22 21.8449 21.0132 22.3084 20.3614 21.7677L13.1327 15.7696C12.4121 15.1717 12.8349 14 13.7712 14ZM13.7712 10L21 10C21.5523 10 22 9.5523 22 9L22 3.0019C22 2.1551 21.0132 1.6916 20.3614 2.2323L13.1327 8.2304C12.4121 8.8283 12.8349 10 13.7712 10Z\" fill=\"none\"/>\n</svg>\n";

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
