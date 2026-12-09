import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: grape. */
@ComponentV2
export struct GrapeIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M9.5002 12.66C8.9628 13.47 8.0436 14 7 14C5.3431 14 4 12.66 4 11C4 9.34 5.3431 8 7 8C8.0436 8 8.9628 8.53 9.5002 9.34M14.4998 9.34C15.0372 8.53 15.9564 8 17 8C18.6569 8 20 9.34 20 11C20 12.66 18.6569 14 17 14C15.9564 14 15.0372 13.47 14.4998 12.66M12 8C10.3431 8 9 9.34 9 11C9 12.66 10.3431 14 12 14C13.6569 14 15 12.66 15 11C15 9.34 13.6569 8 12 8ZM12 8V5C12 3.34 13.3431 2 15 2H16M12.0002 16.66C11.4628 17.47 10.5436 18 9.5 18C7.8431 18 6.5 16.66 6.5 15C6.5 14.64 6.5624 14.3 6.6769 13.98M17.3231 13.98C17.4376 14.3 17.5 14.64 17.5 15C17.5 16.66 16.1569 18 14.5 18C12.8431 18 11.5 16.66 11.5 15C11.5 14.64 11.5624 14.3 11.6769 13.98M14.8231 17.98C14.9376 18.3 15 18.64 15 19C15 20.66 13.6569 22 12 22C10.3431 22 9 20.66 9 19C9 18.64 9.0624 18.3 9.1769 17.98\"/>\n</svg>\n";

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
