import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: send-fast. */
@ComponentV2
export struct SendFastIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M22 2L17.4921 17.236C17.3665 17.6608 16.9762 17.9523 16.5332 17.9523C16.2028 17.9523 15.8937 17.7891 15.7074 17.5162L12.2841 12.502C12.0733 12.1933 11.8067 11.9267 11.498 11.7159L6.4838 8.2926C6.2109 8.1063 6.0477 7.7972 6.0477 7.4668C6.0477 7.0238 6.3392 6.6335 6.764 6.5079L22 2ZM11.9652 12.0348L22 2M2 22L6.5 17.5M2 16L5.5 12.5M8 22L11.5 18.5\" fill=\"none\"/>\n</svg>\n";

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
