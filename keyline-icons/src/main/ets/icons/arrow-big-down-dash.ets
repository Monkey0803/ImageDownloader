import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: arrow-big-down-dash. */
@ComponentV2
export struct ArrowBigDownDashIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M12.7071 21.7071L19.7071 14.7071C19.9931 14.4211 20.0787 13.991 19.9239 13.6173C19.7691 13.2436 19.4045 13 19 13L17 13C16.4477 13 16 12.5523 16 12L16 7C16 6.4477 15.5523 6 15 6L9 6C8.4477 6 8 6.4477 8 7L8 12C8 12.5523 7.5523 13 7 13L5 13C4.5955 13 4.2309 13.2436 4.0761 13.6173C3.9213 13.991 4.0069 14.4211 4.2929 14.7071L11.2929 21.7071C11.6834 22.0976 12.3166 22.0976 12.7071 21.7071ZM8 2L16 2\" fill=\"none\"/>\n</svg>\n";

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
