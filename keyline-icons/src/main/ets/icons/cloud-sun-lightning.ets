import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: cloud-sun-lightning. */
@ComponentV2
export struct CloudSunLightningIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M8.5 18.598C7.572 18.062 7 17.072 7 16C7 14.343 8.343 13 10 13C10 10.515 12.015 8.5 14.5 8.5C16.985 8.5 19 10.515 19 13C20.657 13 22 14.343 22 16C22 17.072 21.428 18.062 20.5 18.598M6.467 9.955C6.163 9.531 6 9.022 6 8.5C6 7.119 7.119 6 8.5 6C8.817 6 9.132 6.06 9.426 6.178M15.5 16L12.5 19H16.5L13.5 22\"/>\n  <path d=\"M3 8.5C3 9.052 2.552 9.5 2 9.5C1.448 9.5 1 9.052 1 8.5C1 7.948 1.448 7.5 2 7.5C2.552 7.5 3 7.948 3 8.5ZM4.904 3.904C4.904 4.456 4.456 4.904 3.904 4.904C3.352 4.904 2.904 4.456 2.904 3.904C2.904 3.352 3.352 2.904 3.904 2.904C4.456 2.904 4.904 3.352 4.904 3.904ZM9.5 2C9.5 2.552 9.052 3 8.5 3C7.948 3 7.5 2.552 7.5 2C7.5 1.448 7.948 1 8.5 1C9.052 1 9.5 1.448 9.5 2ZM14.096 3.904C14.096 4.456 13.649 4.904 13.096 4.904C12.544 4.904 12.096 4.456 12.096 3.904C12.096 3.352 12.544 2.904 13.096 2.904C13.649 2.904 14.096 3.352 14.096 3.904Z\" fill=\"currentColor\" fill-rule=\"evenodd\" clip-rule=\"evenodd\" stroke=\"none\"/>\n</svg>\n";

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
