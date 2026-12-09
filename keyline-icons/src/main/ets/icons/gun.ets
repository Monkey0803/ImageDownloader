import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: gun. */
@ComponentV2
export struct GunIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M11.244 10H18.5L19.5 9H20.5C21.3284 9 22 8.32843 22 7.5V6C22 5.4477 21.5523 5 21 5H19M11.244 10C10.8024 10 10.4131 10.2897 10.2862 10.7127L7.4276 19.5747C7.1738 20.4207 6.3952 21 5.5119 21H4.1881C2.8483 21 1.8874 19.7085 2.2724 18.4253L3.95 13.5C4.23733 12.6667 4.5 11 3.656 10M11.244 10H3.656M3.656 10H3C2.4477 10 2 9.5523 2 9L3 5H19M19 5V3M16 10L14.8292 12.3416C14.321 13.358 13.2822 14 12.1459 14H9.5\"/>\n</svg>\n";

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
