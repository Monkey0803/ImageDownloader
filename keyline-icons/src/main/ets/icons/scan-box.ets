import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: scan-box. */
@ComponentV2
export struct ScanBoxIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M3 8V6C3 4.343 4.3431 3 6 3H8M16 3H18C19.6569 3 21 4.343 21 6V8M21 16V18C21 19.657 19.6569 21 18 21H16M8 21H6C4.3431 21 3 19.657 3 18V16M7.1542 9.503L7.1542 9.503M7.1542 9.503L12 12M16.8458 9.503C16.9447 9.66 17 9.844 17 10.037V13.963C17 14.339 16.789 14.684 16.4538 14.854L12.4538 16.891C12.3112 16.964 12.1556 17 12 17C11.8444 17 11.6888 16.964 11.5463 16.891L7.5463 14.854C7.2111 14.684 7 14.339 7 13.963V10.037C7 9.844 7.0553 9.66 7.1542 9.503M7.1542 9.503C7.2486 9.354 7.3827 9.229 7.5463 9.146L11.5463 7.109C11.8314 6.964 12.1687 6.964 12.4538 7.109L16.4538 9.146C16.6174 9.229 16.7515 9.354 16.8458 9.503M12 12L16.8458 9.503M12 12V17\"/>\n</svg>\n";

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
