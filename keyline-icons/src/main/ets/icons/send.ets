import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: send. */
@ComponentV2
export struct SendIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M2.7164 7.7054L22 2L16.2946 21.2836C16.0554 22.0918 14.985 22.2598 14.5098 21.5637L9.9303 14.8559C9.7195 14.5471 9.4529 14.2805 9.1441 14.0697L2.4363 9.4902C1.7402 9.015 1.9082 7.9446 2.7164 7.7054ZM9.6113 14.3887L22 2\" fill=\"none\"/>\n</svg>\n";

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
