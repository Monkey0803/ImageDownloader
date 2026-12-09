import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: necktie. */
@ComponentV2
export struct NecktieIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M13.5 6.5L14.5613 3.3162C14.5953 3.2142 14.6126 3.1075 14.6126 3C14.6126 2.4477 14.1649 2 13.6126 2H10.3874C9.8351 2 9.3874 2.4477 9.3874 3C9.3874 3.1075 9.4047 3.2142 9.4387 3.3162L10.5 6.5M13.5 6.5L15.9711 16.5544C15.9903 16.6325 16 16.7125 16 16.7929C16 17.0011 15.935 17.2041 15.8141 17.3736L12.8142 21.5806C12.6265 21.8438 12.3232 22 12 22C11.6768 22 11.3735 21.8438 11.1858 21.5806L8.1859 17.3736C8.065 17.2041 8 17.0011 8 16.7929C8 16.7125 8.0097 16.6325 8.0289 16.5544L10.5 6.5M13.5 6.5H10.5\"/>\n</svg>\n";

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
