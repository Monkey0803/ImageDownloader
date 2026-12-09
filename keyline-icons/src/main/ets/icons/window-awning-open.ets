import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: window-awning-open. */
@ComponentV2
export struct WindowAwningOpenIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M12 3H4.8417C4.3553 3 3.9394 3.35 3.8564 3.829L3.0477 8.5L2.3106 12.757C2.1528 13.389 2.6302 14 3.2808 14H4M4 14V21M4 14H12M3.0477 8.5H12M20 14H20.7192C21.3698 14 21.8472 13.389 21.6894 12.757L20.9523 8.5L20.1436 3.829C20.0606 3.35 19.6447 3 19.1583 3H12M12 3V8.5M20 14V21M20 14H12M20.9523 8.5H12M12 8.5V14M2 21H4M4 21H20M20 21H22\"/>\n</svg>\n";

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
