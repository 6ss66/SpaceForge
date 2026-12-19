/**
 * 空间造物局 - 缩略图组件
 */
import { Catalog } from '../model/Catalog';
import { ItemCodec } from '../logic/Codec';
import { PlatePainter } from './PlatePainter';

@Component
export struct ThumbView {
  @Prop plateId: string = 'dorm';
  @Prop itemsJson: string = '[]';
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .onReady(() => {
        PlatePainter.drawThumb(this.ctx, Catalog.findPlate(this.plateId),
          ItemCodec.decode(this.itemsJson), this.ctx.width, this.ctx.height);
      })
  }
}
