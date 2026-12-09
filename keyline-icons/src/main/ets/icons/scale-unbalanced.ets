import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: scale-unbalanced. */
@ComponentV2
export struct ScaleUnbalancedIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M2.0503 12.7501L4.5188 7.4839C4.71 7.0761 5.29 7.0761 5.4812 7.4839L7.9497 12.7501C8.0794 13.0268 7.9499 13.3572 7.66 13.454C5.8867 14.0457 4.1133 14.0457 2.34 13.454C2.0501 13.3572 1.9206 13.0268 2.0503 12.7501ZM16.0503 16.2501L18.5188 10.9839C18.71 10.5761 19.29 10.5761 19.4812 10.9839L21.9497 16.2501C22.0794 16.5268 21.9499 16.8572 21.66 16.954C19.8867 17.5457 18.1133 17.5457 16.34 16.954C16.0501 16.8572 15.9206 16.5268 16.0503 16.2501ZM14 4C14 5.1046 13.1046 6 12 6C10.8954 6 10 5.1046 10 4C10 2.8954 10.8954 2 12 2C13.1046 2 14 2.8954 14 4ZM14.0615 4.5202C14.6777 5.4604 17.4759 7.2809 19.8678 6.0323M10.1906 3.5121C9.194 4.0324 5.8632 4.2567 4.3842 2M12 6L12 22M7 22L17 22\" fill=\"none\"/>\n</svg>\n";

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
