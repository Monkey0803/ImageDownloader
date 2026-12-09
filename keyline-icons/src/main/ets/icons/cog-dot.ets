import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: cog-dot. */
@ComponentV2
export struct CogDotIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M20 12C20 16.42 16.4182 20 12 20M20 12H22M20 12H14M12 20C7.5818 20 4 16.42 4 12M12 20V22M4 12C4 7.58 7.5818 4 12 4V2M4 12H2M14 12C14 10.9 13.1046 10 12 10C10.8954 10 10 10.9 10 12C10 13.1 10.8954 14 12 14C13.1046 14 14 13.1 14 12ZM7 3.35L8 5.08L10.8366 10M16 18.94L17 20.67M3.3373 7L5.0693 8M18.9257 16L20.6578 17M3.3422 17L5.0743 16M7 20.67L8 18.94L10.854 14M19 2C20.6568 2 22 3.34 22 5C22 6.66 20.6568 8 19 8C17.3432 8 16 6.66 16 5C16 3.34 17.3432 2 19 2Z\"/>\n</svg>\n";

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
