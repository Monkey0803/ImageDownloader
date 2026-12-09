import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: earbuds-off. */
@ComponentV2
export struct EarbudsOffIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M3.7159 3.716C2.6787 4.439 2 5.64 2 7C2 8.901 3.3376 10.539 5.2 10.919C5.6656 11.014 6 11.424 6 11.899V19C6 20.105 6.8954 21 8 21C9.1046 21 10 20.105 10 19V10M14 14V19C14 20.105 14.8954 21 16 21C17.1046 21 18 20.105 18 19V18M6 17H10M14 17H17M18 12.343V11.899C18 11.424 18.3344 11.014 18.8 10.919C20.6624 10.539 22 8.901 22 7C22 4.791 20.2091 3 18 3C15.7909 3 14 4.791 14 7V8.343M2 2L22 22\"/>\n  <path d=\"M19 7C19 7.552 18.5523 8 18 8C17.4477 8 17 7.552 17 7C17 6.448 17.4477 6 18 6C18.5523 6 19 6.448 19 7Z\" fill=\"currentColor\" fill-rule=\"evenodd\" clip-rule=\"evenodd\" stroke=\"none\"/>\n</svg>\n";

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
