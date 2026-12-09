import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: pizza. */
@ComponentV2
export struct PizzaIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M2.0076 20.878L4.2178 2.8781C4.2449 2.6567 4.3454 2.4507 4.5031 2.2929C4.7337 2.0624 5.062 1.9588 5.3831 2.0151C9.5209 2.7408 13.3348 4.724 16.3054 7.6946C19.276 10.6652 21.2592 14.4791 21.9849 18.6169C22.0412 18.938 21.9376 19.2663 21.7071 19.4969C21.5493 19.6546 21.3433 19.7551 21.1219 19.7822L3.122 21.9924C2.4766 22.0716 1.9284 21.5234 2.0076 20.878ZM3.8553 5.8303C11.3469 6.7501 17.2499 12.6531 18.1697 20.1447\" fill=\"none\"/>\n  <path d=\"M8.6196 16.8804C8.6196 17.7088 7.948 18.3804 7.1196 18.3804C6.2912 18.3804 5.6196 17.7088 5.6196 16.8804C5.6196 16.052 6.2912 15.3804 7.1196 15.3804C7.948 15.3804 8.6196 16.052 8.6196 16.8804ZM9.2206 11.8246C9.2206 12.653 8.5491 13.3246 7.7206 13.3246C6.8922 13.3246 6.2206 12.653 6.2206 11.8246C6.2206 10.9962 6.8922 10.3246 7.7206 10.3246C8.5491 10.3246 9.2206 10.9962 9.2206 11.8246ZM13.6754 16.2794C13.6754 17.1078 13.0038 17.7794 12.1754 17.7794C11.347 17.7794 10.6754 17.1078 10.6754 16.2794C10.6754 15.4509 11.347 14.7794 12.1754 14.7794C13.0038 14.7794 13.6754 15.4509 13.6754 16.2794Z\" fill=\"currentColor\" fill-rule=\"evenodd\" clip-rule=\"evenodd\" stroke=\"none\"/>\n</svg>\n";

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
