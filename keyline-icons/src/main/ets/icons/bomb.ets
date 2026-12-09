import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: bomb. */
@ComponentV2
export struct BombIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M10.5858 10.5858L12.9497 8.2218C13.1372 8.0342 13.3916 7.9289 13.6569 7.9289C13.9221 7.9289 14.1765 8.0342 14.364 8.2218L15.7782 9.636C15.9658 9.8235 16.0711 10.0779 16.0711 10.3432C16.0711 10.6084 15.9658 10.8628 15.7782 11.0503L13.4142 13.4142M15.0711 8.9289L16.6874 7.3126M15.6521 3.4489L15.2639 2M19.5158 4.4842L20.5765 3.4235M20.5511 8.3479L22 8.7361M14 16C14 19.3137 11.3137 22 8 22C4.6863 22 2 19.3137 2 16C2 12.6863 4.6863 10 8 10C11.3137 10 14 12.6863 14 16Z\"/>\n</svg>\n";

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
