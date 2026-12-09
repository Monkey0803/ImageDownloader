import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: face-kiss. */
@ComponentV2
export struct FaceKissIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M12.349 21.9939C12.2327 21.998 12.1164 22 12 22C6.4772 22 2 17.5228 2 12C2 6.4772 6.4772 2 12 2C17.5228 2 22 6.4772 22 12C22 12.1164 21.998 12.2327 21.9939 12.349M9 10L9 11M15 10L15 11M18.5 22C16.9032 20.7011 15 19.5833 15 17.9167C15 16.8581 15.9402 16 17.1 16C17.625 16 18.0949 16.182 18.5 16.5C18.9051 16.182 19.375 16 19.9 16C21.0598 16 22 16.8581 22 17.9167C22 19.5833 20.0968 20.7011 18.5 22Z\"/>\n  <path d=\"M12 16.5C12 17.3284 11.3284 18 10.5 18C9.6716 18 9 17.3284 9 16.5C9 15.6716 9.6716 15 10.5 15C11.3284 15 12 15.6716 12 16.5Z\" fill=\"currentColor\" stroke=\"none\"/>\n</svg>\n";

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
