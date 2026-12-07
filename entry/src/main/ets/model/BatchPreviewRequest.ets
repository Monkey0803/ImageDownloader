import { PictureItem } from './Models';

/** 一次批量预览的输入：当前来源组的图片、起点和网页 Referer。 */
export class BatchPreviewRequest {
  pictures: PictureItem[] = [];
  startId: string = '';
  /** 网页组的来源页 URL；直链组为空，每张图使用自己的 URL 作为 Referer。 */
  referer: string = '';
}
