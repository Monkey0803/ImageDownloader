import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: cloud-sun-rain. */
@ComponentV2
export struct CloudSunRainIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M8.5 18.598C7.5718 18.062 7 17.072 7 16C7 14.343 8.3431 13 10 13C10 10.515 12.0147 8.5 14.5 8.5C16.9853 8.5 19 10.515 19 13C20.6569 13 22 14.343 22 16C22 17.072 21.4282 18.062 20.5 18.598M6.4672 9.955C6.1634 9.531 6 9.022 6 8.5C6 7.119 7.1193 6 8.5 6C8.8173 6 9.1317 6.06 9.4264 6.178M12.5 19V22M16.5 19V22\"/>\n  <path d=\"M3 8.5C3 9.052 2.5523 9.5 2 9.5C1.4477 9.5 1 9.052 1 8.5C1 7.948 1.4477 7.5 2 7.5C2.5523 7.5 3 7.948 3 8.5ZM4.9038 3.904C4.9038 4.456 4.4561 4.904 3.9038 4.904C3.3515 4.904 2.9038 4.456 2.9038 3.904C2.9038 3.352 3.3515 2.904 3.9038 2.904C4.4561 2.904 4.9038 3.352 4.9038 3.904ZM9.5 2C9.5 2.552 9.0523 3 8.5 3C7.9477 3 7.5 2.552 7.5 2C7.5 1.448 7.9477 1 8.5 1C9.0523 1 9.5 1.448 9.5 2ZM14.0962 3.904C14.0962 4.456 13.6485 4.904 13.0962 4.904C12.5439 4.904 12.0962 4.456 12.0962 3.904C12.0962 3.352 12.5439 2.904 13.0962 2.904C13.6485 2.904 14.0962 3.352 14.0962 3.904Z\" fill=\"currentColor\" fill-rule=\"evenodd\" clip-rule=\"evenodd\" stroke=\"none\"/>\n</svg>\n";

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
