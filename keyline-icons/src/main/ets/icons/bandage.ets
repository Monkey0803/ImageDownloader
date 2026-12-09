import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: bandage. */
@ComponentV2
export struct BandageIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M14.4645 3.8787C15.0271 3.3161 15.7901 3 16.5858 3C17.3814 3 18.1445 3.3161 18.7071 3.8787L20.1213 5.2929C20.6839 5.8555 21 6.6186 21 7.4142C21 8.2099 20.6839 8.9729 20.1213 9.5355L9.5355 20.1213C8.9729 20.6839 8.2099 21 7.4142 21C6.6186 21 5.8555 20.6839 5.2929 20.1213L3.8787 18.7071C3.3161 18.1445 3 17.3814 3 16.5858C3 15.7901 3.3161 15.0271 3.8787 14.4645L14.4645 3.8787ZM12 6.3431L17.6569 12M6.3431 12L12 17.6569\" fill=\"none\"/>\n</svg>\n";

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
