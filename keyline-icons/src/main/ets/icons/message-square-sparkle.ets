import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: message-square-sparkle. */
@ComponentV2
export struct MessageSquareSparkleIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M6 3L18 3C19.6569 3 21 4.3431 21 6L21 14C21 15.6569 19.6569 17 18 17L7 17L3 21L3 6C3 4.3431 4.3431 3 6 3ZM12.4596 7.3123L12.9704 8.5043C13.0716 8.7404 13.2596 8.9284 13.4957 9.0296L14.6877 9.5404C15.0917 9.7136 15.0917 10.2864 14.6877 10.4596L13.4957 10.9704C13.2596 11.0716 13.0716 11.2596 12.9704 11.4957L12.4596 12.6877C12.2864 13.0917 11.7136 13.0917 11.5404 12.6877L11.0296 11.4957C10.9284 11.2596 10.7404 11.0716 10.5043 10.9704L9.3123 10.4596C8.9083 10.2864 8.9083 9.7136 9.3123 9.5404L10.5043 9.0296C10.7404 8.9284 10.9284 8.7404 11.0296 8.5043L11.5404 7.3123C11.7136 6.9083 12.2864 6.9083 12.4596 7.3123Z\"/>\n</svg>\n";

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
