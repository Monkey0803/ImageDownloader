import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: mouse-pointer. */
@ComponentV2
export struct MousePointerIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M3.9234 3.0362L20.5197 8.5617C21.1348 8.7665 21.1656 9.6249 20.5669 9.8733L16.3895 11.6064C15.7315 11.8794 15.5619 12.7334 16.0656 13.2372L20.7071 17.8787C21.0976 18.2692 21.0976 18.9024 20.7071 19.2929L19.2929 20.7071C18.9024 21.0976 18.2692 21.0976 17.8787 20.7071L13.2324 16.0608C12.7423 15.5707 11.9142 15.7158 11.6199 16.3433L9.6254 20.596C9.3537 21.1753 8.5124 21.1204 8.3182 20.5107L3.0341 3.9139C2.8602 3.3678 3.3796 2.8551 3.9234 3.0362Z\" fill=\"none\"/>\n</svg>\n";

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
