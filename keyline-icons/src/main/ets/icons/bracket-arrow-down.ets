import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: bracket-arrow-down. */
@ComponentV2
export struct BracketArrowDownIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M4 11.1093V6C4 3.79086 5.79086 2 8 2H16C18.2091 2 20 3.79086 20 6V11.1093M12 21.2307V11.1093M6.5 16.17L11.6314 21.8359C11.8296 22.0547 12.1704 22.0547 12.3686 21.8359L17.5 16.17\"/>\n</svg>\n";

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
