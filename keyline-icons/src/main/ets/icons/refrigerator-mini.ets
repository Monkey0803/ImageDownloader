import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: refrigerator-mini. */
@ComponentV2
export struct RefrigeratorMiniIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M5 20L4 20C2.8954 20 2 19.1046 2 18L2 4C2 2.8954 2.8954 2 4 2L20 2C21.1046 2 22 2.8954 22 4L22 18C22 19.1046 21.1046 20 20 20L5 20ZM2 10L22 10M5 20L5 22M19 20L19 22M6 20L6 18C6 16.8954 6.8954 16 8 16M10 20L10 18C10 16.8954 9.1046 16 8 16M8 16L8 14M14 20L14 18C14 16.8954 14.8954 16 16 16M18 20L18 18C18 16.8954 17.1046 16 16 16M16 16L16 14\" fill=\"none\"/>\n  <path d=\"M7 6C7 6.5523 6.5523 7 6 7C5.4477 7 5 6.5523 5 6C5 5.4477 5.4477 5 6 5C6.5523 5 7 5.4477 7 6Z\" fill=\"currentColor\" stroke=\"none\"/>\n</svg>\n";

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
