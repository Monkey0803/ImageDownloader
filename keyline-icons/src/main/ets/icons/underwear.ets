import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: underwear. */
@ComponentV2
export struct UnderwearIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M3 5L21 5C21.5523 5 22 5.4477 22 6L22 9.2792C22 9.7096 21.7246 10.0918 21.3162 10.2279L18.0016 11.3328C16.749 11.7503 15.7831 12.7591 15.4204 14.0287L14.2072 18.2747C14.0846 18.704 13.6922 19 13.2457 19L10.7543 19C10.3078 19 9.9154 18.704 9.7928 18.2747L8.5796 14.0287C8.2169 12.7591 7.251 11.7503 5.9984 11.3328L2.6838 10.2279C2.2754 10.0918 2 9.7096 2 9.2792L2 6C2 5.4477 2.4477 5 3 5Z\"/>\n</svg>\n";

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
