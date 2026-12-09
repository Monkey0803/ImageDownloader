import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: electric-kettle. */
@ComponentV2
export struct ElectricKettleIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M7.5 5.5H5C3.8954 5.5 3 6.4 3 7.5V9.41C3 10.14 3.0388 10.88 3.3833 11.52C3.8221 12.33 4.6422 13.23 6 13.5M16.5 5.5H19.9955C20.7545 5.5 21.2368 6.31 20.8734 6.98L18.5 11M11 9V13M6 21H19M18 17H6.9592C6.4231 17 5.9813 16.58 5.9784 16.04C5.955 11.61 6.8978 3 12 3C16.7762 3 18.8149 8.93 18.9879 16C19.0014 16.55 18.5523 17 18 17Z\"/>\n</svg>\n";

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
