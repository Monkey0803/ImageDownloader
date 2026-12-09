import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: tree-deciduous. */
@ComponentV2
export struct TreeDeciduousIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M7.6015 6.545C8.0395 4.5184 9.8424 3 12 3C14.1576 3 15.9605 4.5184 16.3985 6.545C16.5946 6.5153 16.7955 6.5 17 6.5C19.2091 6.5 21 8.2909 21 10.5C21 12.1811 19.9629 13.62 18.4936 14.2118C18.3842 16.0462 16.8619 17.5 15 17.5C13.7268 17.5 12.6124 16.8202 12 15.8037C11.3876 16.8202 10.2732 17.5 9 17.5C7.1381 17.5 5.6158 16.0462 5.5063 14.2117C4.0371 13.62 3 12.1811 3 10.5C3 8.2909 4.7909 6.5 7 6.5C7.2045 6.5 7.4054 6.5153 7.6017 6.545ZM12 21L12 11.5M10.5 10L12 11.5L13.5 10\" fill=\"none\"/>\n</svg>\n";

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
