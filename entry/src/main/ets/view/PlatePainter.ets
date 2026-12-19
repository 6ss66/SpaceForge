/**
 * 空间造物局 - Canvas 绘制（底图 + 物件 + 缩略图）
 */
import { BasePlate, SpaceItem } from '../model/Types';
import { Catalog } from '../model/Catalog';

export class PlatePainter {
  /** 绘制底图：地面底色、网格、墙体、门/展位标记 */
  static drawPlate(ctx: CanvasRenderingContext2D, plate: BasePlate, scale: number, ox: number, oy: number): void {
    const w: number = plate.wCm * scale;
    const h: number = plate.hCm * scale;

    ctx.fillStyle = plate.floorColor;
    ctx.fillRect(ox, oy, w, h);

    // 网格线
    ctx.strokeStyle = 'rgba(60,50,40,0.10)';
    ctx.lineWidth = 1;
    let x: number = plate.gridCm;
    while (x < plate.wCm) {
      ctx.beginPath();
      ctx.moveTo(ox + x * scale, oy);
      ctx.lineTo(ox + x * scale, oy + h);
      ctx.stroke();
      x = x + plate.gridCm;
    }
    let y: number = plate.gridCm;
    while (y < plate.hCm) {
      ctx.beginPath();
      ctx.moveTo(ox, oy + y * scale);
      ctx.lineTo(ox + w, oy + y * scale);
      ctx.stroke();
      y = y + plate.gridCm;
    }

    // 墙体
    ctx.strokeStyle = plate.wallColor;
    ctx.lineWidth = 4;
    ctx.strokeRect(ox, oy, w, h);

    // 底图特征标记
    if (plate.id === 'dorm') {
      // 左墙门洞（用地面色断开墙体，再画门扇短线）
      ctx.fillStyle = plate.floorColor;
      ctx.fillRect(ox - 2, oy + h - 80 * scale, 8, 70 * scale);
      ctx.strokeStyle = 'rgba(60,50,40,0.35)';
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.moveTo(ox, oy + h - 80 * scale);
      ctx.lineTo(ox + 46 * scale, oy + h - 80 * scale);
      ctx.stroke();
      // 上墙窗户（浅蓝带）
      ctx.fillStyle = 'rgba(110,145,185,0.35)';
      ctx.fillRect(ox + 90 * scale, oy - 1, 130 * scale, 5);
      ctx.strokeStyle = 'rgba(110,145,185,0.6)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(ox + 90 * scale, oy + 2);
      ctx.lineTo(ox + 220 * scale, oy + 2);
      ctx.stroke();
    } else if (plate.id === 'booth') {
      // 展位台面（顶部）与展线
      ctx.fillStyle = 'rgba(120,150,180,0.35)';
      ctx.fillRect(ox, oy, w, 18 * scale);
      ctx.strokeStyle = 'rgba(120,150,180,0.6)';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(ox, oy + h - 20 * scale);
      ctx.lineTo(ox + w, oy + h - 20 * scale);
      ctx.stroke();
    } else {
      // 活动空间：中心舞台区域
      ctx.fillStyle = 'rgba(150,140,190,0.20)';
      ctx.fillRect(ox + plate.wCm * scale / 2 - 100 * scale, oy + 60 * scale, 200 * scale, 140 * scale);
    }
  }

  /** 绘制单个物件（支持旋转） */
  static drawItem(ctx: CanvasRenderingContext2D, item: SpaceItem, scale: number, ox: number, oy: number): void {
    const cx: number = ox + (item.x + item.w / 2) * scale;
    const cy: number = oy + (item.y + item.h / 2) * scale;
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(item.rot * Math.PI / 180);
    ctx.fillStyle = Catalog.colorOf(item.kind);
    ctx.fillRect(-item.w * scale / 2, -item.h * scale / 2, item.w * scale, item.h * scale);
    ctx.restore();
  }

  /** 列表缩略图：按比例把整块底图缩放到给定尺寸 */
  static drawThumb(ctx: CanvasRenderingContext2D, plate: BasePlate, items: SpaceItem[],
                   width: number, height: number): void {
    ctx.clearRect(0, 0, width, height);
    if (width <= 0 || height <= 0) {
      return;
    }
    const scale: number = Math.min(width / plate.wCm, height / plate.hCm);
    const ox: number = (width - plate.wCm * scale) / 2;
    const oy: number = (height - plate.hCm * scale) / 2;
    PlatePainter.drawPlate(ctx, plate, scale, ox, oy);
    for (let i = 0; i < items.length; i++) {
      PlatePainter.drawItem(ctx, items[i], scale, ox, oy);
    }
  }
}
