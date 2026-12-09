import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: layers-3. */
@ComponentV2
export struct Layers3Icon {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\n  <path d=\"M18.7611 9.75L21.4382 11.082C22.1873 11.455 22.1873 12.545 21.4382 12.918L18.7611 14.25L12.4382 17.397C12.1616 17.534 11.8384 17.534 11.5618 17.397L5.2389 14.25L2.5618 12.918C1.8127 12.545 1.8127 11.455 2.5618 11.082L5.2389 9.75M18.7611 9.75L14.2402 12L12.4382 12.897C12.1616 13.034 11.8384 13.034 11.5618 12.897L9.7599 12L5.2389 9.75L2.5619 8.418C1.8128 8.045 1.8128 6.955 2.5619 6.582L11.5618 2.103C11.8384 1.966 12.1616 1.966 12.4382 2.103L21.4382 6.582C22.1873 6.955 22.1873 8.045 21.4382 8.418L18.7611 9.75ZM5.2389 14.25L2.5619 15.582C1.8128 15.955 1.8128 17.045 2.5619 17.418L11.5618 21.897C11.8384 22.034 12.1616 22.034 12.4382 21.897L21.4382 17.418C22.1873 17.045 22.1873 15.955 21.4382 15.582L18.7611 14.25\"/>\n</svg>\n";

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
