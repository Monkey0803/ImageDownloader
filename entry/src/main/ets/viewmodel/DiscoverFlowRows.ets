import { ScrollAnchorSource } from '../util/ScrollAnchor';
import { PictureItem } from '../model/Models';

export class DiscoverFlowRow {
  key: string = '';
  kind: string = '';
  index: number = 0;
  picture: PictureItem | undefined = undefined;
}

/** Stable source for the lazy discover result flow. */
export class DiscoverFlowRows implements IDataSource, ScrollAnchorSource {
  private items: DiscoverFlowRow[] = [];
  private listeners: DataChangeListener[] = [];

  getKey(index: number): string { return this.items[index].key; }
  totalCount(): number { return this.items.length; }
  getData(index: number): DiscoverFlowRow { return this.items[index]; }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (!this.listeners.includes(listener)) { this.listeners.push(listener); }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    this.listeners = this.listeners.filter((value: DataChangeListener): boolean => value !== listener);
  }

  replace(next: DiscoverFlowRow[]): void {
    const old: DiscoverFlowRow[] = this.items;
    this.items = next;
    const keysChanged: boolean = old.length !== next.length || old.some(
      (row: DiscoverFlowRow, index: number): boolean => row.key !== next[index].key);
    if (keysChanged) {
      this.listeners.forEach((listener: DataChangeListener): void => listener.onDataReloaded());
      return;
    }
    this.listeners.forEach((listener: DataChangeListener): void => {
      for (let index: number = 0; index < next.length; index++) {
        // PictureItem fields are observed directly. Rebinding every unchanged tile creates
        // thousands of unnecessary dependency records during large download batches.
        if (index === 0 || old[index].picture !== next[index].picture
          || old[index].kind !== next[index].kind || old[index].index !== next[index].index) {
          listener.onDataChange(index);
        }
      }
    });
  }
}
