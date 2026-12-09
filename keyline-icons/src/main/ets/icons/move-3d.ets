import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: move-3d. */
@ComponentV2
export struct Move3dIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M8 16L12 13M12 13L16 16M12 13V10M8.4275 8.75L11.5659 3.25C11.7578 2.92 12.2422 2.92 12.4341 3.25L15.5725 8.75C15.763 9.08 15.5223 9.5 15.1384 9.5H8.8616C8.4777 9.5 8.237 9.08 8.4275 8.75ZM19.342 14.36L20.9821 20.38C21.0824 20.74 20.7449 21.08 20.3771 20.98L14.3634 19.34C13.9984 19.24 13.8771 18.78 14.1446 18.52L18.5182 14.14C18.7857 13.87 19.2424 14 19.342 14.36ZM4.658 14.36L3.0179 20.38C2.9176 20.74 3.2551 21.08 3.6229 20.98L9.6366 19.34C10.0016 19.24 10.1229 18.78 9.8554 18.52L5.4818 14.14C5.2143 13.87 4.7576 14 4.658 14.36Z\"/>\n</svg>\n";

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
