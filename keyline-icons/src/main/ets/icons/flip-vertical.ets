import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: flip-vertical. */
@ComponentV2
export struct FlipVerticalIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M16 1.9999C16.5522 2 17 2.4477 17 2.9999C17 3.2652 16.8946 3.5195 16.7071 3.7071L12.7071 7.7071C12.5196 7.8946 12.2652 8 12 8C11.7348 8 11.4804 7.8946 11.2929 7.7071L7.2929 3.7071C7.1054 3.5195 7 3.2652 7 2.9999C7 2.4477 7.4478 2 8 1.9999L16 1.9999ZM16 22.0001C16.5522 22.0001 17 21.5523 17 21.0001C17 20.7348 16.8946 20.4805 16.7071 20.2929L12.7071 16.2929C12.5196 16.1054 12.2652 16 12 16C11.7348 16 11.4804 16.1054 11.2929 16.2929L7.2929 20.2929C7.1054 20.4805 7 20.7348 7 21.0001C7 21.5523 7.4478 22.0001 8 22.0001L16 22.0001ZM22 12L20 12M16 12L14 12M10 12L8 12M4 12L2 12\" fill=\"none\"/>\n</svg>\n";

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
