import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: math-symbols. */
@ComponentV2
export struct MathSymbolsIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M6 3L6 9M3 6L9 6M15 6L21 6M3 14.3333L9 20.3333M9 14.3333L3 20.3333M15 17.3333L21 17.3333\"/>\n  <path d=\"M19.3333 14C19.3333 14.7364 18.7364 15.3333 18 15.3333C17.2636 15.3333 16.6667 14.7364 16.6667 14C16.6667 13.2636 17.2636 12.6667 18 12.6667C18.7364 12.6667 19.3333 13.2636 19.3333 14ZM19.3333 20.6667C19.3333 21.4031 18.7364 22 18 22C17.2636 22 16.6667 21.4031 16.6667 20.6667C16.6667 19.9303 17.2636 19.3334 18 19.3334C18.7364 19.3334 19.3333 19.9303 19.3333 20.6667Z\" fill=\"currentColor\" fill-rule=\"evenodd\" clip-rule=\"evenodd\" stroke=\"none\"/>\n</svg>\n";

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
