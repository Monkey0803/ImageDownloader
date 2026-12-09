import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: sailboat. */
@ComponentV2
export struct SailboatIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M3.0019 16L20.9981 16C21.8542 16 22.3145 17.0058 21.7548 17.6537L19.7948 19.9224C18.6551 21.2417 16.9979 22 15.2545 22L8.7455 22C7.0021 22 5.3449 21.2417 4.2052 19.9224L2.2452 17.6537C1.6855 17.0058 2.1458 16 3.0019 16ZM12.9049 2.2076L18.8503 10.4133C19.3294 11.0744 18.857 12 18.0406 12L12 12L12 2.5009C12 2.0162 12.6205 1.8151 12.9049 2.2076ZM12 5L6.7071 10.2929C6.0771 10.9229 6.5233 12 7.4142 12L12 12M12 12L12 16\" fill=\"none\"/>\n</svg>\n";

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
