import { fileUri } from '@kit.CoreFileKit';
import { BatchPreviewRequest } from '../model/BatchPreviewRequest';
import { PictureItem } from '../model/Models';
import { ViewerSlide } from '../model/PreviewAsset';
import { AuthenticatedPreview, PreviewResult } from '../service/AuthenticatedPreview';
import { DownloadStore } from '../service/DownloadStore';
import { LocalPreview, LocalPreviewFile } from '../service/LocalPreview';

/**
 * 批量审核预览的数据与加载状态。
 *
 * 预览范围固定为一个 `BatchPageGroup`；原图通过 `AuthenticatedPreview` 带来源页
 * Referer/Cookie 下载到临时缓存，已下载的图片优先使用本地文件。
 */
@ObservedV2
export class BatchPreviewViewModel {
  @Trace slides: ViewerSlide[] = [];
  @Trace index: number = 0;
  @Trace busy: boolean = false;
  @Trace pathValue: string = '';
  @Trace uriValue: string = '';
  @Trace message: string = '';

  private pictures: PictureItem[] = [];
  private preview: AuthenticatedPreview = new AuthenticatedPreview();
  private generation: number = 0;
  private alive: boolean = false;

  open(request: BatchPreviewRequest): void {
    this.alive = true;
    this.pictures = request.pictures.slice();
    const slides: ViewerSlide[] = [];
    for (const picture of this.pictures) {
      const slide: ViewerSlide = new ViewerSlide();
      slide.id = picture.uid;
      slide.src = picture.url;
      slide.name = picture.name;
      slide.url = picture.url;
      slide.sourcePage = request.referer.length > 0 ? request.referer : picture.url;
      slide.width = picture.width;
      slide.height = picture.height;
      slide.label = picture.kind === 'livephoto' ? '实况' : 'IMG';
      slides.push(slide);
    }
    this.slides = slides;
    const at: number = this.slides.findIndex((slide: ViewerSlide): boolean => slide.id === request.startId);
    this.index = at >= 0 ? at : 0;
    this.loadCurrent();
  }

  moveTo(next: number): void {
    if (next < 0 || next >= this.slides.length || next === this.index) { return; }
    this.index = next;
    this.loadCurrent();
  }

  currentSlide(): ViewerSlide | undefined {
    return this.index >= 0 && this.index < this.slides.length ? this.slides[this.index] : undefined;
  }

  currentPicture(): PictureItem | undefined {
    return this.index >= 0 && this.index < this.pictures.length ? this.pictures[this.index] : undefined;
  }

  selected(): boolean {
    const picture: PictureItem | undefined = this.currentPicture();
    return picture !== undefined && picture.selected;
  }

  toggleSelected(): void {
    const picture: PictureItem | undefined = this.currentPicture();
    if (picture !== undefined) { picture.selected = !picture.selected; }
  }

  retry(): void { this.loadCurrent(true); }

  stop(): void {
    this.alive = false;
    this.generation++;
    this.preview.cancel();
  }

  private clearPreview(): void {
    this.pathValue = '';
    this.uriValue = '';
    this.message = '';
  }

  private loadCurrent(force: boolean = false): void {
    const slide: ViewerSlide | undefined = this.currentSlide();
    if (slide === undefined) {
      this.generation++;
      this.preview.cancelRequest();
      this.clearPreview();
      this.busy = false;
      return;
    }
    const picture: PictureItem | undefined = this.currentPicture();
    const generation: number = ++this.generation;
    this.preview.cancelRequest();
    this.clearPreview();
    this.busy = false;
    if (picture !== undefined) {
      const local: LocalPreviewFile | undefined =
        LocalPreview.find(slide.url, picture.kind, DownloadStore.downloads);
      if (local !== undefined) {
        const path: string = picture.kind === 'livephoto' ? local.stillPath : local.path;
        if (path.length > 0) {
          let uri: string = '';
          try { uri = fileUri.getUriFromPath(path); } catch (error) {}
          if (uri.length > 0) {
            this.pathValue = path;
            this.uriValue = uri;
            return;
          }
        }
      }
    }
    if (slide.url.length === 0) {
      this.message = '图片地址为空';
      return;
    }
    this.busy = true;
    this.preview.load(slide.url, slide.sourcePage, DownloadStore.context.cacheDir, force)
      .then((result: PreviewResult): void => {
        if (!this.alive || generation !== this.generation) { return; }
        this.pathValue = result.path;
        this.uriValue = result.uri;
        this.message = result.uri.length === 0
          ? (result.message.length > 0 ? result.message : '预览不可用，可重试') : '';
        this.busy = false;
      })
      .catch((): void => {
        if (!this.alive || generation !== this.generation) { return; }
        this.busy = false;
        this.message = '预览加载失败，可重试';
      });
  }
}
