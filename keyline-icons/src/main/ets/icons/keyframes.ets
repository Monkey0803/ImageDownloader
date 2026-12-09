import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: keyframes. */
@ComponentV2
export struct KeyframesIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M8.6022 3.4453C8.7877 3.1671 9.0999 3 9.4343 3C9.7686 3 10.0808 3.1671 10.2663 3.4453L15.7845 11.7226C15.8393 11.8048 15.8685 11.9013 15.8685 12C15.8685 12.0987 15.8393 12.1952 15.7845 12.2774L10.2663 20.5547C10.0808 20.8329 9.7686 21 9.4343 21C9.0999 21 8.7877 20.8329 8.6022 20.5547L3.084 12.2774C3.0292 12.1952 3 12.0987 3 12C3 11.9013 3.0292 11.8048 3.084 11.7226L8.6022 3.4453ZM15.1009 3L20.916 11.7226C20.9708 11.8048 21 11.9013 21 12C21 12.0987 20.9708 12.1952 20.916 12.2774L15.1009 21\" fill=\"none\"/>\n</svg>\n";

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
