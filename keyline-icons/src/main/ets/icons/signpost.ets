import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: signpost. */
@ComponentV2
export struct SignpostIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M7.5 4L18.5426 4C18.7264 4 18.9067 4.0507 19.0636 4.1464L21.521 5.6464C22.1597 6.0363 22.1597 6.9637 21.521 7.3536L19.0636 8.8536C18.9067 8.9493 18.7264 9 18.5426 9L7.5 9C6.6716 9 6 8.3284 6 7.5L6 5.5C6 4.6716 6.6716 4 7.5 4ZM18 14.5L18 16.5C18 17.3284 17.3284 18 16.5 18L5.4574 18C5.2736 18 5.0933 17.9493 4.9364 17.8536L2.479 16.3536C1.8403 15.9637 1.8403 15.0363 2.479 14.6464L4.9364 13.1464C5.0933 13.0507 5.2736 13 5.4574 13L16.5 13C17.3284 13 18 13.6716 18 14.5ZM12 2V4M12 9V13M12 18V22M8 22H16\"/>\n</svg>\n";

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
