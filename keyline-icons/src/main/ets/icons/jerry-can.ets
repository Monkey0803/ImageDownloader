import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: jerry-can. */
@ComponentV2
export struct JerryCanIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M19 6H11.5736C11.1988 6 10.8315 6.11 10.5136 6.3L3.94 10.41C3.3552 10.78 3 11.42 3 12.11V20C3 21.1 3.8954 22 5 22H19C20.1046 22 21 21.1 21 20V8C21 6.9 20.1046 6 19 6ZM19 6V3.5C19 2.67 18.3284 2 17.5 2H14.5C13.6716 2 13 2.67 13 3.5V6M3 6L8 3M10 13V17M10 13H14M10 13L9 12M10 17H14M10 17L9 18M14 13V17M14 13L15 12M14 17L15 18\"/>\n</svg>\n";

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
