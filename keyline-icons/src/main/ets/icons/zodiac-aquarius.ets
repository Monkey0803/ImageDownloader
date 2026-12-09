import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: zodiac-aquarius. */
@ComponentV2
export struct ZodiacAquariusIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M2 10L5.6464 6.3536C5.8417 6.1583 6.1583 6.1583 6.3536 6.3536L9.6464 9.6464C9.8417 9.8417 10.1583 9.8417 10.3536 9.6464L13.6464 6.3536C13.8417 6.1583 14.1583 6.1583 14.3536 6.3536L17.6464 9.6464C17.8417 9.8417 18.1583 9.8417 18.3536 9.6464L22 6M2 18L5.6464 14.3536C5.8417 14.1583 6.1583 14.1583 6.3536 14.3536L9.6464 17.6464C9.8417 17.8417 10.1583 17.8417 10.3536 17.6464L13.6464 14.3536C13.8417 14.1583 14.1583 14.1583 14.3536 14.3536L17.6464 17.6464C17.8417 17.8417 18.1583 17.8417 18.3536 17.6464L22 14\"/>\n</svg>\n";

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
