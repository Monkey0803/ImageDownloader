import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: briefcase-off. */
@ComponentV2
export struct BriefcaseOffIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M9.3418 3.685C9.8604 3.257 10.5252 3 11.25 3L12.75 3C14.4069 3 15.75 4.3431 15.75 6L15.75 6.5M2 10.5C4.0312 11.6425 8.1252 12.2049 12.1871 12.1871M17.4665 11.8096C19.3378 11.5292 20.9464 11.0926 22 10.5M20.5619 20.5619C20.1069 20.8398 19.5722 21 19 21L5 21C3.3431 21 2 19.6569 2 18L2 9.5C2 7.8431 3.3431 6.5 5 6.5L6.5 6.5M12.1569 6.5L19 6.5C20.6569 6.5 22 7.8431 22 9.5L22 16.3431M9.5 12.1132L9.5 13.5C9.5 14.6046 10.3954 15.5 11.5 15.5L12.5 15.5C13.3111 15.5 14.0094 15.0172 14.3233 14.3233M2 2L22 22\"/>\n</svg>\n";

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
