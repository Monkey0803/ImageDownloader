import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: bottle-champagne. */
@ComponentV2
export struct BottleChampagneIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M5.5 5V6.5C5.5 8.5 3 9.5 3 12V15M5.5 5H8.5M5.5 5C5.2239 5 5 4.7761 5 4.5V2.5C5 2.2239 5.2239 2 5.5 2H8.5C8.7761 2 9 2.2239 9 2.5V4.5C9 4.7761 8.7761 5 8.5 5M3 15V20C3 21.1046 3.8954 22 5 22H9C10.1046 22 11 21.1046 11 20V15M3 15H11M11 15V12C11 9.5 8.5 8.5 8.5 6.5V5M18 16C19.1046 16 21 14.2091 21 12V6H15V12C15 14.2091 16.8954 16 18 16ZM18 16V22M18 22H15M18 22H21\"/>\n</svg>\n";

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
