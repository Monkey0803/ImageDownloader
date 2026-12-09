import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: snorkel. */
@ComponentV2
export struct SnorkelIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M5 8L15 8C16.6569 8 18 9.3431 18 11C18 13.2091 16.2091 15 14 15L12.9142 15C12.649 15 12.3946 14.8946 12.2071 14.7071L10.7929 13.2929C10.6054 13.1054 10.351 13 10.0858 13L9.9142 13C9.649 13 9.3946 13.1054 9.2071 13.2929L7.7929 14.7071C7.6054 14.8946 7.351 15 7.0858 15L6 15C3.7909 15 2 13.2091 2 11C2 9.3431 3.3431 8 5 8ZM22 5L22 14C22 16.7614 19.7614 19 17 19L10 19\"/>\n</svg>\n";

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
