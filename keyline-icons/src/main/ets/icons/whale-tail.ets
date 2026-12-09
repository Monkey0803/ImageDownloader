import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: whale-tail. */
@ComponentV2
export struct WhaleTailIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M8.5 14L8.9134 12.39C8.9709 12.16 9 11.93 9 11.7C9 10.71 8.4652 9.79 7.5913 9.28L6.5 8.64C4.949 7.73 4 6.1 4 4.34V3.49C4 3.05 4.545 2.83 4.8638 3.15L4.9393 3.22C5.6185 3.88 6.5396 4.25 7.5 4.25C8.4604 4.25 9.3815 4.62 10.0607 5.29L12 7.18M15.5 14.5L15.0584 12.35C15.0196 12.16 15 11.96 15 11.77C15 10.74 15.5541 9.78 16.4597 9.25L17.5 8.65C19.051 7.74 20 6.1 20 4.34V3.49C20 3.05 19.455 2.83 19.1362 3.15L19.0607 3.22C18.3815 3.88 17.4604 4.25 16.5 4.25C15.5396 4.25 14.6185 4.63 13.9393 5.29L12 7.18M2 14.5C2.9123 13.54 4.1772 13 5.5 13C6.8228 13 8.0877 13.54 9 14.5C9.9123 15.46 11.1772 16 12.5 16C13.8228 16 15.0877 15.46 16 14.5C16.9123 13.54 18.1772 13 19.5 13C20.4 13 21.3 13.25 22 13.7M2 19.5C2.9123 18.54 4.1772 18 5.5 18C6.8228 18 8.0877 18.54 9 19.5C9.9123 20.46 11.1772 21 12.5 21C13.8228 21 15.0877 20.46 16 19.5C16.9123 18.54 18.1772 18 19.5 18C20.4 18 21.3 18.25 22 18.7\"/>\n</svg>\n";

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
