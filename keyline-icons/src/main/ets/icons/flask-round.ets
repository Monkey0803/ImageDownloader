import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: flask-round. */
@ComponentV2
export struct FlaskRoundIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M10.5 2L13.5 2C14.0523 2 14.5 2.4477 14.5 3L14.5 7.8063C14.5 8.1889 14.7184 8.5381 15.0625 8.7055C17.4713 9.8774 19 12.3213 19 15C19 18.866 15.866 22 12 22C8.134 22 5 18.866 5 15C5 12.3213 6.5287 9.8774 8.9375 8.7055C9.2816 8.5381 9.5 8.1889 9.5 7.8063L9.5 3C9.5 2.4477 9.9477 2 10.5 2ZM8 2L16 2M5.0718 16L18.9282 16\" fill=\"none\"/>\n</svg>\n";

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
