/**
 * 空间造物局 - 布局引擎（纯函数集合，可独立单元测试）
 * 负责：旋转规范化、包围盒计算、边界夹紧、重叠检测、缩放/旋转/移动约束
 */
import { BasePlate, Bounds, ConflictPair, LayoutReport, SpaceItem } from '../model/Types';

export class LayoutEngine {
  /** 物件最小边长(cm) */
  static readonly MIN_SIDE: number = 20;
  /** 物件最大边长(cm) */
  static readonly MAX_SIDE: number = 400;
  /** 判定"明显重叠"的面积占比阈值 */
  static readonly OVERLAP_RATIO: number = 0.15;
  /** 边界判定容差(cm) */
  static readonly TOLERANCE: number = 0.5;

  /** 角度规范化到 [0,360) 的整数 */
  static normalizeRotation(deg: number): number {
    let value: number = Math.round(deg) % 360;
    if (value < 0) {
      value = value + 360;
    }
    if (value === 360) {
      value = 0;
    }
    return value;
  }

  /** 旋转后的外接矩形（轴对齐包围盒） */
  static aabb(item: SpaceItem): Bounds {
    const rad: number = LayoutEngine.normalizeRotation(item.rot) * Math.PI / 180;
    const cos: number = Math.abs(Math.cos(rad));
    const sin: number = Math.abs(Math.sin(rad));
    const halfX: number = (item.w / 2) * cos + (item.h / 2) * sin;
    const halfY: number = (item.w / 2) * sin + (item.h / 2) * cos;
    const cx: number = item.x + item.w / 2;
    const cy: number = item.y + item.h / 2;
    return new Bounds(cx - halfX, cy - halfY, cx + halfX, cy + halfY);
  }

  /** 物件是否完整位于底图内（含容差） */
  static isInside(item: SpaceItem, plate: BasePlate): boolean {
    const b: Bounds = LayoutEngine.aabb(item);
    const t: number = LayoutEngine.TOLERANCE;
    return b.left >= -t && b.top >= -t && b.right <= plate.wCm + t && b.bottom <= plate.hCm + t;
  }

  /** 把物件整体平移到合法区域（越界时贴边），返回新对象 */
  static clampToPlate(item: SpaceItem, plate: BasePlate): SpaceItem {
    const copy: SpaceItem = SpaceItem.clone(item);
    const b: Bounds = LayoutEngine.aabb(copy);
    let dx: number = 0;
    let dy: number = 0;
    if (b.left < 0) {
      dx = -b.left;
    } else if (b.right > plate.wCm) {
      dx = plate.wCm - b.right;
    }
    if (b.top < 0) {
      dy = -b.top;
    } else if (b.bottom > plate.hCm) {
      dy = plate.hCm - b.bottom;
    }
    copy.x = copy.x + dx;
    copy.y = copy.y + dy;
    return copy;
  }

  /** 将物件移动到指定位置并夹紧在底图内 */
  static moveTo(item: SpaceItem, targetX: number, targetY: number, plate: BasePlate): SpaceItem {
    const copy: SpaceItem = SpaceItem.clone(item);
    copy.x = targetX;
    copy.y = targetY;
    return LayoutEngine.clampToPlate(copy, plate);
  }

  /** 以中心为基准缩放（factor>1 放大，<1 缩小），边长受 MIN_SIDE/MAX_SIDE 约束 */
  static resizeBy(item: SpaceItem, factor: number, plate: BasePlate): SpaceItem {
    if (!(factor > 0)) {
      throw new Error('缩放比例必须大于 0');
    }
    const copy: SpaceItem = SpaceItem.clone(item);
    const cx: number = item.x + item.w / 2;
    const cy: number = item.y + item.h / 2;
    let newW: number = item.w * factor;
    let newH: number = item.h * factor;
    // 单边不超过全局上下限，也不超过底图本身尺寸（否则永远放不进画布）
    newW = Math.max(LayoutEngine.MIN_SIDE, Math.min(LayoutEngine.MAX_SIDE, Math.min(plate.wCm, newW)));
    newH = Math.max(LayoutEngine.MIN_SIDE, Math.min(LayoutEngine.MAX_SIDE, Math.min(plate.hCm, newH)));
    copy.w = Math.round(newW * 10) / 10;
    copy.h = Math.round(newH * 10) / 10;
    copy.x = cx - copy.w / 2;
    copy.y = cy - copy.h / 2;
    return LayoutEngine.clampToPlate(copy, plate);
  }

  /** 以中心为基准旋转（度数增量），旋转后仍夹紧在底图内 */
  static rotateBy(item: SpaceItem, deltaDeg: number, plate: BasePlate): SpaceItem {
    const copy: SpaceItem = SpaceItem.clone(item);
    const cx: number = item.x + item.w / 2;
    const cy: number = item.y + item.h / 2;
    copy.rot = LayoutEngine.normalizeRotation(item.rot + deltaDeg);
    copy.x = cx - copy.w / 2;
    copy.y = cy - copy.h / 2;
    return LayoutEngine.clampToPlate(copy, plate);
  }

  /** 两个物件的重叠面积占较小物件面积的比例，0 表示不重叠 */
  static overlapRatio(a: SpaceItem, b: SpaceItem): number {
    const ba: Bounds = LayoutEngine.aabb(a);
    const bb: Bounds = LayoutEngine.aabb(b);
    const left: number = Math.max(ba.left, bb.left);
    const top: number = Math.max(ba.top, bb.top);
    const right: number = Math.min(ba.right, bb.right);
    const bottom: number = Math.min(ba.bottom, bb.bottom);
    if (right <= left || bottom <= top) {
      return 0;
    }
    const interArea: number = (right - left) * (bottom - top);
    const minArea: number = Math.min(ba.area(), bb.area());
    if (minArea <= 0) {
      return 0;
    }
    return interArea / minArea;
  }

  /** 找出所有明显重叠的物件对 */
  static findConflicts(items: SpaceItem[], threshold: number): ConflictPair[] {
    const result: ConflictPair[] = [];
    for (let i = 0; i < items.length; i++) {
      for (let j = i + 1; j < items.length; j++) {
        const ratio: number = LayoutEngine.overlapRatio(items[i], items[j]);
        if (ratio >= threshold) {
          result.push(new ConflictPair(items[i].id, items[j].id, Math.round(ratio * 100) / 100));
        }
      }
    }
    return result;
  }

  /** 生成布局检查报告：越界物件 + 重叠冲突 */
  static inspect(items: SpaceItem[], plate: BasePlate): LayoutReport {
    const outIds: string[] = [];
    for (let i = 0; i < items.length; i++) {
      if (!LayoutEngine.isInside(items[i], plate)) {
        outIds.push(items[i].id);
      }
    }
    return new LayoutReport(outIds, LayoutEngine.findConflicts(items, LayoutEngine.OVERLAP_RATIO));
  }

  /** 把所有物件夹回底图内，返回新数组 */
  static clampAll(items: SpaceItem[], plate: BasePlate): SpaceItem[] {
    const result: SpaceItem[] = [];
    for (let i = 0; i < items.length; i++) {
      result.push(LayoutEngine.clampToPlate(items[i], plate));
    }
    return result;
  }
}
