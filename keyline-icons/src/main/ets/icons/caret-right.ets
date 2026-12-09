import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: caret-right. */
@ComponentV2
export struct CaretRightIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M17.7413 12.456L6.7841 18.9273C6.43652 19.1326 6 18.8787 6 18.4713L6 5.52868C6 5.12126 6.43651 4.86742 6.7841 5.0727L17.7413 11.544C18.0862 11.7477 18.0862 12.2523 17.7413 12.456Z\"/>\n</svg>\n";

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
