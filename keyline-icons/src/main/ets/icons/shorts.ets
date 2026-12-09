import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: shorts. */
@ComponentV2
export struct ShortsIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M4 8V6C4 4.9 4.8954 4 6 4H18C19.1046 4 20 4.9 20 6V8M4 8L2.0338 17.07C1.8211 18.22 2.635 19.31 3.8151 19.46L8.107 19.98C9.1466 20.11 10.1195 19.46 10.3736 18.46L11.4975 14.04C11.6284 13.53 12.3716 13.53 12.5025 14.04L13.6264 18.46C13.8805 19.46 14.8534 20.11 15.893 19.98L20.1849 19.46C21.365 19.31 22.1789 18.22 21.9662 17.07L20 8M4 8H8M20 8H16\"/>\n</svg>\n";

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
