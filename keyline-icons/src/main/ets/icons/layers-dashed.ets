import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: layers-dashed. */
@ComponentV2
export struct LayersDashedIcon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M9 3.35L11.5618 2.1011C11.8384 1.9663 12.1616 1.9663 12.4382 2.1011L15 3.35M19 5.3L21.4382 6.4886C22.1873 6.8538 22.1873 7.9212 21.4382 8.2864L19 9.475M15 11.425L12.4382 12.6739C12.1616 12.8087 11.8384 12.8087 11.5618 12.6739L9 11.425M5 9.475L2.5618 8.2864C1.8127 7.9212 1.8127 6.8538 2.5618 6.4886L5 5.3M2 12.625L11.5618 17.2864C11.8384 17.4212 12.1616 17.4212 12.4382 17.2864L22 12.625M2 17.2375L11.5618 21.8989C11.8384 22.0337 12.1616 22.0337 12.4382 21.8989L22 17.2375\"/>\n</svg>\n";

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
