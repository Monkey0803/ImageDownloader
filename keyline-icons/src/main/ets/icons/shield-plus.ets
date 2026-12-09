import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: shield-plus. */
@ComponentV2
export struct ShieldPlusIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M8 12H16M12 8V16M5.1825 5.168C7.8303 4.854 9.8295 3.532 11.0242 2.373C11.537 1.876 12.463 1.876 12.9758 2.373C14.1705 3.532 16.1697 4.854 18.8175 5.168C19.4672 5.246 20 5.751 20 6.383V12.571C20 14.345 19.7111 16.151 18.612 17.573C17.4097 19.128 15.5033 20.87 12.8298 21.853C12.2945 22.049 11.7055 22.049 11.1702 21.853C8.4967 20.87 6.5903 19.128 5.388 17.573C4.2889 16.151 4 14.345 4 12.571V6.383C4 5.751 4.5328 5.246 5.1825 5.168Z\"/>\n</svg>\n";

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
