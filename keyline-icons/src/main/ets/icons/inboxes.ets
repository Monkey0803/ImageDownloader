import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: inboxes. */
@ComponentV2
export struct InboxesIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M2 13V9.0015C2 8.448 2.1531 7.9052 2.4424 7.4334L3.6696 5.4319C4.215 4.5423 5.1836 4 6.2271 4H13.7729M10.2271 8H17.7729C18.8164 8 19.785 8.5423 20.3304 9.4319L21.5576 11.4334C21.8469 11.9052 22 12.448 22 13.0015V17C22 18.6569 20.6569 20 19 20H9C7.3431 20 6 18.6569 6 17V13.0015C6 12.448 6.1531 11.9052 6.4424 11.4334L7.6696 9.4319C8.215 8.5423 9.1836 8 10.2271 8ZM6 13H10L12 16H16L18 13H22\"/>\n</svg>\n";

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
