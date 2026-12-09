import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: light-min. */
@ComponentV2
export struct LightMinIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M8 16H16\"/>\n  <path d=\"M13 8C13 8.55 12.5523 9 12 9C11.4477 9 11 8.55 11 8C11 7.45 11.4477 7 12 7C12.5523 7 13 7.45 13 8ZM23 16C23 16.55 22.5523 17 22 17C21.4477 17 21 16.55 21 16C21 15.45 21.4477 15 22 15C22.5523 15 23 15.45 23 16ZM3 16C3 16.55 2.5523 17 2 17C1.4477 17 1 16.55 1 16C1 15.45 1.4477 15 2 15C2.5523 15 3 15.45 3 16Z\" fill=\"currentColor\" fill-rule=\"evenodd\" clip-rule=\"evenodd\" stroke=\"none\"/>\n  <path d=\"M7.5 10.5C7.5 11.05 7.0523 11.5 6.5 11.5C5.9477 11.5 5.5 11.05 5.5 10.5C5.5 9.95 5.9477 9.5 6.5 9.5C7.0523 9.5 7.5 9.95 7.5 10.5ZM18.5 10.5C18.5 11.05 18.0523 11.5 17.5 11.5C16.9477 11.5 16.5 11.05 16.5 10.5C16.5 9.95 16.9477 9.5 17.5 9.5C18.0523 9.5 18.5 9.95 18.5 10.5Z\" fill=\"currentColor\" fill-rule=\"evenodd\" clip-rule=\"evenodd\" stroke=\"none\"/>\n</svg>\n";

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
