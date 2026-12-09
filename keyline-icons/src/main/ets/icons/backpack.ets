import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: backpack. */
@ComponentV2
export struct BackpackIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M15 6C17.7614 6 20 8.239 20 11V19C20 20.657 18.6569 22 17 22H7C5.3431 22 4 20.657 4 19V11C4 8.239 6.2386 6 9 6M15 6H9M15 6V5C15 3.343 13.6569 2 12 2C10.3431 2 9 3.343 9 5V6M4 15H20M10 10H14M8 15V18\"/>\n</svg>\n";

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
