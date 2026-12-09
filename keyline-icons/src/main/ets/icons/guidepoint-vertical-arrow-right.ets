import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: guidepoint-vertical-arrow-right. */
@ComponentV2
export struct GuidepointVerticalArrowRightIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M7 8C5.3432 8 4 6.66 4 5C4 3.34 5.3432 2 7 2C8.6568 2 10 3.34 10 5C10 6.66 8.6568 8 7 8ZM7 8V16M7 16C8.6568 16 10 17.34 10 19C10 20.66 8.6568 22 7 22C5.3432 22 4 20.66 4 19C4 17.34 5.3432 16 7 16ZM14.749 8.07L19.7478 11.52C20.0841 11.73 20.0841 12.27 19.7478 12.48L14.749 15.93C14.4153 16.14 14 15.87 14 15.45V8.55C14 8.13 14.4153 7.86 14.749 8.07Z\"/>\n</svg>\n";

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
