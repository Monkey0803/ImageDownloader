import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: gamepad-off. */
@ComponentV2
export struct GamepadOffIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M15.2301 18.0472L14.6927 16.9524C14.3276 16.2085 13.5449 15.7333 12.6845 15.7333L11.3155 15.7333C10.4551 15.7333 9.6724 16.2085 9.3073 16.9524L8.7698 18.0472C8.1849 19.2389 6.931 20 5.5529 20C3.4158 20 1.7624 18.2114 2.0274 16.1864L3.1639 7.5039C3.3095 6.3923 3.9237 5.4347 4.8029 4.8029M9.6569 4L16.6797 4C18.7922 4 20.5741 5.5022 20.8361 7.5039L21.9726 16.1864C21.9789 16.2349 21.9842 16.2833 21.9884 16.3315M7 10L10 10M9 9L9 12M2 2L22 22\"/>\n  <path d=\"M16.6464 8.1464C16.8417 7.9512 17.1583 7.9512 17.3536 8.1464L17.8536 8.6464C18.0488 8.8417 18.0488 9.1583 17.8536 9.3536L17.3536 9.8536C17.1583 10.0488 16.8417 10.0488 16.6464 9.8536L16.1464 9.3536C15.9512 9.1583 15.9512 8.8417 16.1464 8.6464Z\" fill=\"currentColor\" stroke=\"none\"/>\n</svg>\n";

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
