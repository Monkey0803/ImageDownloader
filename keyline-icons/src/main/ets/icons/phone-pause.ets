import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: phone-pause. */
@ComponentV2
export struct PhonePauseIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M18 2V8M22 2V8M2 4C2 2.9 2.8954 2 4 2H7C8.1046 2 9 2.9 9 4V7C9 7.63 8.7036 8.22 8.2 8.6L7.7388 8.95C7.487 9.13 7.3388 9.43 7.3388 9.75C7.3388 9.9 7.374 10.05 7.4417 10.19C8.8053 12.96 11.0448 15.19 13.8121 16.56C13.9496 16.63 14.1008 16.66 14.2541 16.66C14.5688 16.66 14.8652 16.51 15.0541 16.26L15.4 15.8C15.7777 15.3 16.3705 15 17 15H20C21.1046 15 22 15.9 22 17V20C22 21.1 21.1046 22 20 22C10.0589 22 2 13.94 2 4Z\"/>\n</svg>\n";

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
