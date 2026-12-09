import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: globe-network. */
@ComponentV2
export struct GlobeNetworkIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M12 2C16.1421 2 19.5 5.3579 19.5 9.5C19.5 13.6421 16.1421 17 12 17C7.8579 17 4.5 13.6421 4.5 9.5C4.5 5.3579 7.8579 2 12 2ZM4.5 9.5H19.5M12 2C13.6667 4.25 14.5 6.875 14.5 9.5C14.5 12.125 13.6667 14.75 12 17C10.3333 14.75 9.5 12.125 9.5 9.5C9.5 6.875 10.3333 4.25 12 2ZM12 17V21.5M3 21.5H21\"/>\n  <path d=\"M12 20C12.8284 20 13.5 20.6716 13.5 21.5C13.5 22.3284 12.8284 23 12 23C11.1716 23 10.5 22.3284 10.5 21.5C10.5 20.6716 11.1716 20 12 20Z\" fill=\"currentColor\" stroke=\"none\"/>\n</svg>\n";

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
