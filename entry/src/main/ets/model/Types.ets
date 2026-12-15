/**
 * 空间造物局 - 领域数据模型
 * 所有尺寸单位为厘米(cm)，旋转角度单位为度(°)
 */

/** 物件种类定义（调色板中的一种可摆放物件） */
export class ItemDef {
  readonly kind: string;
  readonly label: string;
  readonly color: string;
  readonly defaultW: number;
  readonly defaultH: number;

  constructor(kind: string, label: string, color: string, defaultW: number, defaultH: number) {
    this.kind = kind;
    this.label = label;
    this.color = color;
    this.defaultW = defaultW;
    this.defaultH = defaultH;
  }
}

/** 空间底图（房间/展位平面） */
export class BasePlate {
  readonly id: string;
  readonly name: string;
  readonly tag: string;
  readonly wCm: number;
  readonly hCm: number;
  readonly gridCm: number;
  readonly floorColor: string;
  readonly wallColor: string;

  constructor(id: string, name: string, tag: string, wCm: number, hCm: number,
              gridCm: number, floorColor: string, wallColor: string) {
    this.id = id;
    this.name = name;
    this.tag = tag;
    this.wCm = wCm;
    this.hCm = hCm;
    this.gridCm = gridCm;
    this.floorColor = floorColor;
    this.wallColor = wallColor;
  }
}

/** 画布上的一个物件实例 */
export class SpaceItem {
  id: string;
  kind: string;
  label: string;
  x: number;
  y: number;
  w: number;
  h: number;
  rot: number;
  z: number;

  constructor(id: string, kind: string, label: string, x: number, y: number,
              w: number, h: number, rot: number, z: number) {
    this.id = id;
    this.kind = kind;
    this.label = label;
    this.x = x;
    this.y = y;
    this.w = w;
    this.h = h;
    this.rot = rot;
    this.z = z;
  }

  static empty(): SpaceItem {
    return new SpaceItem('', '', '', 0, 0, 1, 1, 0, 0);
  }

  static clone(src: SpaceItem): SpaceItem {
    return new SpaceItem(src.id, src.kind, src.label, src.x, src.y, src.w, src.h, src.rot, src.z);
  }
}

/** 一份完整方案（含物件布局），用于持久化与编辑 */
export class SchemeData {
  id: string;
  name: string;
  baseId: string;
  items: SpaceItem[];
  updatedAt: number;

  constructor(id: string, name: string, baseId: string, items: SpaceItem[], updatedAt: number) {
    this.id = id;
    this.name = name;
    this.baseId = baseId;
    this.items = items;
    this.updatedAt = updatedAt;
  }

  static clone(src: SchemeData): SchemeData {
    const copyItems: SpaceItem[] = [];
    for (let i = 0; i < src.items.length; i++) {
      copyItems.push(SpaceItem.clone(src.items[i]));
    }
    return new SchemeData(src.id, src.name, src.baseId, copyItems, src.updatedAt);
  }
}

/** 布局检查报告：越界物件 + 重叠冲突对 */
export class LayoutReport {
  outOfBoundsIds: string[];
  conflicts: ConflictPair[];

  constructor(outOfBoundsIds: string[], conflicts: ConflictPair[]) {
    this.outOfBoundsIds = outOfBoundsIds;
    this.conflicts = conflicts;
  }

  static empty(): LayoutReport {
    return new LayoutReport([], []);
  }

  totalIssues(): number {
    return this.outOfBoundsIds.length + this.conflicts.length;
  }

  isOutOfBounds(id: string): boolean {
    return this.outOfBoundsIds.indexOf(id) >= 0;
  }

  isConflicting(id: string): boolean {
    for (let i = 0; i < this.conflicts.length; i++) {
      const p: ConflictPair = this.conflicts[i];
      if (p.aId === id || p.bId === id) {
        return true;
      }
    }
    return false;
  }
}

/** 两个物件之间的重叠冲突 */
export class ConflictPair {
  aId: string;
  bId: string;
  ratio: number;

  constructor(aId: string, bId: string, ratio: number) {
    this.aId = aId;
    this.bId = bId;
    this.ratio = ratio;
  }
}

/** 物件包围盒（旋转后按外接矩形计算） */
export class Bounds {
  left: number;
  top: number;
  right: number;
  bottom: number;

  constructor(left: number, top: number, right: number, bottom: number) {
    this.left = left;
    this.top = top;
    this.right = right;
    this.bottom = bottom;
  }

  width(): number {
    return this.right - this.left;
  }

  height(): number {
    return this.bottom - this.top;
  }

  area(): number {
    return this.width() * this.height();
  }
}
