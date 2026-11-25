/** Stable cross-page identity for a gallery tile and its full-screen preview. */
export class PreviewTransition {
  static sharedId(id: string): string {
    const normalized: string = id.trim();
    return normalized.length > 0 ? 'preview-image:' + normalized : '';
  }
}
