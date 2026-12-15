/**
 * 空间造物局 - 底图与物件目录（静态业务数据）
 */
import { BasePlate, ItemDef } from './Types';

export class Catalog {
  /** 3 种空间底图 */
  static readonly PLATES: BasePlate[] = [
    new BasePlate('dorm', '宿舍四人间', '4.0 × 3.5 m', 400, 350, 50, '#F6F1E7', '#D9C9AE'),
    new BasePlate('booth', '社团展位', '6.0 × 3.0 m', 600, 300, 50, '#ECF2F7', '#BFD3E2'),
    new BasePlate('studio', '小型活动空间', '8.0 × 5.0 m', 800, 500, 50, '#F1F0F6', '#CFCBE0')
  ];

  /** 8 种可摆放物件 */
  static readonly ITEMS: ItemDef[] = [
    new ItemDef('bed', '单人床', '#7DA2D8', 90, 200),
    new ItemDef('desk', '书桌', '#C9975B', 120, 60),
    new ItemDef('chair', '椅子', '#8E8E93', 45, 45),
    new ItemDef('wardrobe', '衣柜', '#A5836C', 100, 60),
    new ItemDef('shelf', '展架', '#6D9E7A', 80, 40),
    new ItemDef('plant', '绿植', '#5AA469', 50, 50),
    new ItemDef('lamp', '落地灯', '#E2B54A', 40, 40),
    new ItemDef('rug', '地毯', '#D98C8C', 180, 120)
  ];

  static findPlate(id: string): BasePlate {
    for (let i = 0; i < Catalog.PLATES.length; i++) {
      if (Catalog.PLATES[i].id === id) {
        return Catalog.PLATES[i];
      }
    }
    return Catalog.PLATES[0];
  }

  static findItemDef(kind: string): ItemDef | null {
    for (let i = 0; i < Catalog.ITEMS.length; i++) {
      if (Catalog.ITEMS[i].kind === kind) {
        return Catalog.ITEMS[i];
      }
    }
    return null;
  }

  static colorOf(kind: string): string {
    const def: ItemDef | null = Catalog.findItemDef(kind);
    return def === null ? '#999999' : def.color;
  }

  static labelOf(kind: string): string {
    const def: ItemDef | null = Catalog.findItemDef(kind);
    return def === null ? kind : def.label;
  }
}
