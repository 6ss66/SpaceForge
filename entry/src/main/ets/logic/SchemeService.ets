/**
 * 空间造物局 - 方案业务规则
 * 名称校验、新建方案、添加物件（自动寻找空位，避免一落子就重叠）
 */
import { BasePlate, ItemDef, SchemeData, SpaceItem } from '../model/Types';
import { Catalog } from '../model/Catalog';
import { LayoutEngine } from './LayoutEngine';

export class PlacePoint {
  x: number;
  y: number;

  constructor(x: number, y: number) {
    this.x = x;
    this.y = y;
  }
}

export class SchemeService {
  /** 方案名称最大长度 */
  static readonly NAME_MAX: number = 20;
  /** 单个方案最多物件数 */
  static readonly MAX_ITEMS: number = 40;
  /** 自动寻找空位时的扫描步长(cm) */
  static readonly SCAN_STEP: number = 25;

  private static seq: number = 0;

  /** 生成唯一 id */
  static nextId(prefix: string): string {
    SchemeService.seq = SchemeService.seq + 1;
    return prefix + '_' + Date.now().toString(36) + '_' + SchemeService.seq.toString(36);
  }

  /**
   * 校验方案名称：去空格后 1~20 字符，且与已有名称不重复。
   * 返回规范化后的名称，非法时抛出异常。
   */
  static validateName(raw: string, existingNames: string[]): string {
    if (raw === undefined || raw === null) {
      throw new Error('方案名称不能为空');
    }
    const name: string = raw.trim();
    if (name.length < 1) {
      throw new Error('方案名称不能为空');
    }
    if (name.length > SchemeService.NAME_MAX) {
      throw new Error(`方案名称不能超过${SchemeService.NAME_MAX}个字符`);
    }
    for (let i = 0; i < existingNames.length; i++) {
      if (existingNames[i] === name) {
        throw new Error('已存在同名方案，请换一个名称');
      }
    }
    return name;
  }

  /** 新建空白方案 */
  static newScheme(name: string, baseId: string): SchemeData {
    const plate: BasePlate = Catalog.findPlate(baseId);
    return new SchemeData(SchemeService.nextId('scheme'), name, plate.id, [], Date.now());
  }

  /**
   * 在底图上为物件寻找一个不与现有物件明显重叠的位置。
   * 找不到时退回画布中心附近。
   */
  static findFreeSpot(items: SpaceItem[], def: ItemDef, plate: BasePlate): PlacePoint {
    const step: number = SchemeService.SCAN_STEP;
    let y: number = step;
    while (y + def.defaultH <= plate.hCm) {
      let x: number = step;
      while (x + def.defaultW <= plate.wCm) {
        const probe: SpaceItem = new SpaceItem('probe', def.kind, def.label, x, y,
          def.defaultW, def.defaultH, 0, 0);
        let blocked: boolean = false;
        for (let i = 0; i < items.length; i++) {
          if (LayoutEngine.overlapRatio(probe, items[i]) >= LayoutEngine.OVERLAP_RATIO) {
            blocked = true;
            break;
          }
        }
        if (!blocked) {
          return new PlacePoint(x, y);
        }
        x = x + step;
      }
      y = y + step;
    }
    return new PlacePoint(Math.max(0, (plate.wCm - def.defaultW) / 2),
      Math.max(0, (plate.hCm - def.defaultH) / 2));
  }

  /**
   * 往方案里添加一个物件。超过上限时抛异常。
   */
  static addItem(scheme: SchemeData, kind: string, plate: BasePlate): SpaceItem {
    if (scheme.items.length >= SchemeService.MAX_ITEMS) {
      throw new Error(`单个方案最多摆放${SchemeService.MAX_ITEMS}个物件`);
    }
    const def: ItemDef | null = Catalog.findItemDef(kind);
    if (def === null) {
      throw new Error('未知的物件类型: ' + kind);
    }
    const spot: PlacePoint = SchemeService.findFreeSpot(scheme.items, def, plate);
    let maxZ: number = 0;
    for (let i = 0; i < scheme.items.length; i++) {
      if (scheme.items[i].z > maxZ) {
        maxZ = scheme.items[i].z;
      }
    }
    const item: SpaceItem = new SpaceItem(SchemeService.nextId('item'), def.kind, def.label,
      spot.x, spot.y, def.defaultW, def.defaultH, 0, maxZ + 1);
    scheme.items.push(item);
    scheme.updatedAt = Date.now();
    return item;
  }

  /** 计算方案当前的冲突数量（用于列表展示） */
  static conflictCount(scheme: SchemeData, plate: BasePlate): number {
    return LayoutEngine.inspect(scheme.items, plate).conflicts.length;
  }

  /** 方案统计文本，例如 "12 个物件 · 2 处重叠" */
  static summary(scheme: SchemeData, plate: BasePlate): string {
    const conflicts: number = SchemeService.conflictCount(scheme, plate);
    if (conflicts === 0) {
      return `${scheme.items.length} 个物件 · 无冲突`;
    }
    return `${scheme.items.length} 个物件 · ${conflicts} 处重叠`;
  }
}
