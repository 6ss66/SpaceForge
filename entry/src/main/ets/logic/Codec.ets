/**
 * 空间造物局 - 序列化编解码
 * 用于撤销/重做快照、数据库字段、草稿缓存
 */
import { SpaceItem } from '../model/Types';

interface ItemJson {
  id: string;
  kind: string;
  label: string;
  x: number;
  y: number;
  w: number;
  h: number;
  rot: number;
  z: number;
}

export class ItemCodec {
  static encode(items: SpaceItem[]): string {
    return JSON.stringify(items);
  }

  static decode(json: string): SpaceItem[] {
    const result: SpaceItem[] = [];
    if (json === undefined || json === null || json.length === 0) {
      return result;
    }
    const parsed: ItemJson[] = JSON.parse(json) as ItemJson[];
    for (let i = 0; i < parsed.length; i++) {
      const it: ItemJson = parsed[i];
      result.push(new SpaceItem(it.id, it.kind, it.label, it.x, it.y, it.w, it.h, it.rot, it.z));
    }
    return result;
  }

  /** 判断两份快照是否等价（用于跳过无效操作） */
  static same(a: string, b: string): boolean {
    return a === b;
  }
}
