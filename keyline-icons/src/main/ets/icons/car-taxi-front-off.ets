import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: car-taxi-front-off. */
@ComponentV2
export struct CarTaxiFrontOffIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M12 12L6 12C5.6494 12 5.3128 12.0602 5 12.1707M19 20L19 22L18 22L18 20M19 20L18 20M5 20C3.3431 20 3 18.6569 3 17L3 15C3 13.6937 3.8348 12.5825 5 12.1707M5 20L5 22L6 22L6 20M5 20L6 20M6.7046 6.7046C6.1473 7.1736 5.7609 7.8441 5.6611 8.6143L5.3518 11L5 12.1707M6 20L18 20M5.3518 11L3.5 11M7 16L8 16M19 12.1707C20.1652 12.5825 21 13.6937 21 15L21 15.3431M15.3638 6C16.8716 6 18.1451 7.1191 18.3389 8.6143L18.6482 11L19 12.1707M15.3638 6L11.6569 6M15.3638 6L13.5 2L10.5 2L9.5963 3.9395M18.6482 11L20.5 11M2 2L22 22\" fill=\"none\"/>\n</svg>\n";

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
