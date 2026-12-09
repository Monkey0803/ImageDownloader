import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: shepherds-hut. */
@ComponentV2
export struct ShepherdsHutIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M18 4C20.2091 4 22 5.79 22 8V16C22 17.1 21.1046 18 20 18H18M18 4V8M18 4H13M18 18V16M18 18V20M18 8H13M18 8V12M13 4V8M13 4H7M7 18C5.8954 18 5 18.9 5 20C5 21.1 5.8954 22 7 22C8.1046 22 9 21.1 9 20C9 18.9 8.1046 18 7 18ZM7 18H4C2.8954 18 2 17.1 2 16V6C2 4.9 2.8954 4 4 4H7M7 18H13M7 4V2M13 18V16M13 18V20M13 8V12M13 12H18M13 12V16M18 12V16M13 16H18M13 20H18M13 20V22M18 20V22M2 8H4.5C5.3284 8 6 8.67 6 9.5V10.5C6 11.33 5.3284 12 4.5 12H2\"/>\n</svg>\n";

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
