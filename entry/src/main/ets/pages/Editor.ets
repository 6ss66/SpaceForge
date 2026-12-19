/**
 * 空间造物局 - 编辑器页面
 * 职责：二维画布编辑（添加/选中/拖动/缩放/旋转/删除/置顶/复制）、
 *       边界与重叠反馈、撤销重做、方案保存、草稿自动保存与恢复
 */
import { router, promptAction, LengthMetrics } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { BasePlate, ItemDef, LayoutReport, SchemeData, SpaceItem } from '../model/Types';
import { Catalog } from '../model/Catalog';
import { LayoutEngine } from '../logic/LayoutEngine';
import { LayoutHistory } from '../logic/LayoutHistory';
import { ItemCodec } from '../logic/Codec';
import { SchemeService } from '../logic/SchemeService';
import { SchemeRepository } from '../store/SchemeRepository';
import { EditorStateStore, EditorDraft } from '../store/EditorStateStore';
import { PlatePainter } from '../view/PlatePainter';

interface EditorParams {
  schemeId: string;
}

/** 工具条按钮规格，按引用传参以保证状态变化能刷新 @Builder */
interface ToolSpec {
  label: string;
  symbol: string;
  enabled: boolean;
  action: () => void;
}

@Entry
@Component
struct Editor {
  @State schemeId: string = '';
  @State schemeName: string = '未命名方案';
  @State baseId: string = 'dorm';
  @State items: SpaceItem[] = [];
  @State selectedId: string = '';
  @State pxPerCm: number = 1;
  @State offsetX: number = 0;
  @State offsetY: number = 0;
  @State issues: LayoutReport = LayoutReport.empty();
  @State canUndo: boolean = false;
  @State canRedo: boolean = false;
  @State dirty: boolean = false;
  @State toast: string = '';
  @State loaded: boolean = false;

  private canvasW: number = 0;
  private canvasH: number = 0;
  private repo: SchemeRepository = new SchemeRepository();
  private store: EditorStateStore = new EditorStateStore();
  private history: LayoutHistory = new LayoutHistory('[]', 80);
  private dragId: string = '';
  private dragStartX: number = 0;
  private dragStartY: number = 0;
  private pinchBase: SpaceItem | null = null;
  private boundaryHint: boolean = false;
  private toastTimer: number = -1;
  private draftTimer: number = -1;
  private bgSettings: RenderingContextSettings = new RenderingContextSettings(true);
  private bgCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.bgSettings);

  aboutToAppear(): void {
    this.bootstrap();
  }

  onPageHide(): void {
    this.flushDraft();
  }

  private getHostContext(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private plate(): BasePlate {
    return Catalog.findPlate(this.baseId);
  }

  private async bootstrap(): Promise<void> {
    const context: common.UIAbilityContext = this.getHostContext();
    try {
      await this.repo.init(context);
      await this.store.init(context);
      const params: EditorParams = router.getParams() as EditorParams;
      this.schemeId = params.schemeId;
      const data: SchemeData | null = await this.repo.findById(this.schemeId);
      if (data === null) {
        this.showToast('方案不存在，已返回方案库');
        router.back();
        return;
      }
      this.schemeName = data.name;
      this.baseId = data.baseId;
      this.items = data.items;
      // 优先恢复未保存的草稿（进程被杀后的现场）
      const draft: EditorDraft | null = await this.store.loadDraft(context);
      if (draft !== null && draft.schemeId === this.schemeId && draft.items.length > 0) {
        this.items = draft.items;
        this.dirty = true;
        this.showToast('已恢复上次未保存的编辑');
      }
      this.history.reset(ItemCodec.encode(this.items));
      this.refreshIssues();
      this.refreshHistoryFlags();
      this.loaded = true;
      this.computeScale();
    } catch (err) {
      this.showToast('加载方案失败：' + (err as Error).message);
    }
  }

  private computeScale(): void {
    if (this.canvasW <= 0 || this.canvasH <= 0) {
      return;
    }
    const plate: BasePlate = this.plate();
    const s: number = Math.min(this.canvasW / plate.wCm, this.canvasH / plate.hCm);
    this.pxPerCm = s;
    this.offsetX = (this.canvasW - plate.wCm * s) / 2;
    this.offsetY = (this.canvasH - plate.hCm * s) / 2;
    this.drawBackground();
  }

  private drawBackground(): void {
    if (this.canvasW <= 0 || this.canvasH <= 0) {
      return;
    }
    this.bgCtx.clearRect(0, 0, this.canvasW, this.canvasH);
    this.bgCtx.fillStyle = '#F3EFE7';
    this.bgCtx.fillRect(0, 0, this.canvasW, this.canvasH);
    PlatePainter.drawPlate(this.bgCtx, this.plate(), this.pxPerCm, this.offsetX, this.offsetY);
  }

  private findItem(id: string): SpaceItem | null {
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].id === id) {
        return this.items[i];
      }
    }
    return null;
  }

  private selectedItem(): SpaceItem | null {
    if (this.selectedId.length === 0) {
      return null;
    }
    return this.findItem(this.selectedId);
  }

  private replaceItem(next: SpaceItem): void {
    const arr: SpaceItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      const cur: SpaceItem = this.items[i];
      arr.push(cur.id === next.id ? next : SpaceItem.clone(cur));
    }
    this.items = arr;
  }

  private refreshIssues(): void {
    this.issues = LayoutEngine.inspect(this.items, this.plate());
  }

  private refreshHistoryFlags(): void {
    this.canUndo = this.history.canUndo();
    this.canRedo = this.history.canRedo();
  }

  /** 提交一次可撤销的操作 */
  private commit(action: string): void {
    const recorded: boolean = this.history.record(ItemCodec.encode(this.items));
    this.refreshHistoryFlags();
    this.refreshIssues();
    if (recorded) {
      this.dirty = true;
      this.scheduleDraft();
    }
  }

  private scheduleDraft(): void {
    if (this.draftTimer !== -1) {
      clearTimeout(this.draftTimer);
    }
    this.draftTimer = setTimeout(() => {
      this.flushDraft();
    }, 700);
  }

  private flushDraft(): void {
    if (!this.loaded || this.schemeId.length === 0) {
      return;
    }
    const draft: EditorDraft = new EditorDraft(this.schemeId, this.schemeName, this.baseId,
      this.items, Date.now());
    this.store.saveDraft(this.getHostContext(), draft).catch((err: Error) => {
      this.showToast('草稿保存失败：' + err.message);
    });
  }

  private undo(): void {
    try {
      const snap: string = this.history.undo();
      this.items = ItemCodec.decode(snap);
      this.refreshHistoryFlags();
      this.refreshIssues();
      this.dirty = true;
      this.scheduleDraft();
      this.showToast('已撤销');
    } catch (err) {
      this.showToast((err as Error).message);
    }
  }

  private redo(): void {
    try {
      const snap: string = this.history.redo();
      this.items = ItemCodec.decode(snap);
      this.refreshHistoryFlags();
      this.refreshIssues();
      this.dirty = true;
      this.scheduleDraft();
      this.showToast('已重做');
    } catch (err) {
      this.showToast((err as Error).message);
    }
  }

  private addObject(kind: string): void {
    try {
      const current: SchemeData = new SchemeData(this.schemeId, this.schemeName, this.baseId,
        this.items, Date.now());
      SchemeService.addItem(current, kind, this.plate());
      this.items = current.items;
      const added: SpaceItem = this.items[this.items.length - 1];
      this.selectedId = added.id;
      this.commit('添加' + added.label);
      this.showToast('已添加「' + added.label + '」');
    } catch (err) {
      this.showToast((err as Error).message);
    }
  }

  private deleteSelected(): void {
    const target: SpaceItem | null = this.selectedItem();
    if (target === null) {
      this.showToast('请先选中一个物件');
      return;
    }
    const arr: SpaceItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].id !== target.id) {
        arr.push(SpaceItem.clone(this.items[i]));
      }
    }
    this.items = arr;
    this.selectedId = '';
    this.commit('删除' + target.label);
    this.showToast('已删除「' + target.label + '」');
  }

  private duplicateSelected(): void {
    const target: SpaceItem | null = this.selectedItem();
    if (target === null) {
      this.showToast('请先选中一个物件');
      return;
    }
    if (this.items.length >= SchemeService.MAX_ITEMS) {
      this.showToast(`单个方案最多摆放${SchemeService.MAX_ITEMS}个物件`);
      return;
    }
    let maxZ: number = 0;
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].z > maxZ) {
        maxZ = this.items[i].z;
      }
    }
    const copy: SpaceItem = SpaceItem.clone(target);
    copy.id = SchemeService.nextId('item');
    copy.z = maxZ + 1;
    copy.x = target.x + 15;
    copy.y = target.y + 15;
    const placed: SpaceItem = LayoutEngine.clampToPlate(copy, this.plate());
    this.items = this.items.concat([placed]);
    this.selectedId = placed.id;
    this.commit('复制' + target.label);
    this.showToast('已复制「' + target.label + '」');
  }

  private rotateSelected(delta: number): void {
    const target: SpaceItem | null = this.selectedItem();
    if (target === null) {
      this.showToast('请先选中一个物件');
      return;
    }
    this.replaceItem(LayoutEngine.rotateBy(target, delta, this.plate()));
    this.commit('旋转' + delta + '°');
  }

  private resizeSelected(factor: number): void {
    const target: SpaceItem | null = this.selectedItem();
    if (target === null) {
      this.showToast('请先选中一个物件');
      return;
    }
    this.replaceItem(LayoutEngine.resizeBy(target, factor, this.plate()));
    this.commit(factor > 1 ? '放大物件' : '缩小物件');
  }

  private bringToFront(): void {
    const target: SpaceItem | null = this.selectedItem();
    if (target === null) {
      this.showToast('请先选中一个物件');
      return;
    }
    let maxZ: number = 0;
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].z > maxZ) {
        maxZ = this.items[i].z;
      }
    }
    const copy: SpaceItem = SpaceItem.clone(target);
    copy.z = maxZ + 1;
    this.replaceItem(copy);
    this.commit('置顶物件');
    this.showToast('已置于最上层');
  }

  private fixAll(): void {
    const clamped: SpaceItem[] = LayoutEngine.clampAll(this.items, this.plate());
    let changed: boolean = false;
    for (let i = 0; i < clamped.length; i++) {
      if (clamped[i].x !== this.items[i].x || clamped[i].y !== this.items[i].y) {
        changed = true;
      }
    }
    this.items = clamped;
    if (changed) {
      this.commit('一键归位');
      this.showToast('已把越界物件拉回画布');
    } else {
      this.refreshIssues();
      this.showToast('没有越界物件');
    }
  }

  private selectItem(id: string): void {
    this.selectedId = id;
  }

  // ----- 手势处理 -----
  private beginDrag(id: string): void {
    const target: SpaceItem | null = this.findItem(id);
    if (target === null) {
      return;
    }
    this.selectedId = id;
    this.dragId = id;
    this.dragStartX = target.x;
    this.dragStartY = target.y;
    this.boundaryHint = false;
  }

  private onDrag(dx: number, dy: number): void {
    if (this.dragId.length === 0) {
      return;
    }
    const target: SpaceItem | null = this.findItem(this.dragId);
    if (target === null) {
      return;
    }
    const desiredX: number = this.dragStartX + dx / this.pxPerCm;
    const desiredY: number = this.dragStartY + dy / this.pxPerCm;
    const moved: SpaceItem = LayoutEngine.moveTo(target, desiredX, desiredY, this.plate());
    if (Math.abs(moved.x - desiredX) > 0.8 || Math.abs(moved.y - desiredY) > 0.8) {
      this.boundaryHint = true;
    }
    this.replaceItem(moved);
    this.refreshIssues();
  }

  private endDrag(): void {
    if (this.dragId.length === 0) {
      return;
    }
    this.dragId = '';
    this.commit('移动物件');
    if (this.boundaryHint) {
      this.showToast('已到达画布边界，物件被限制在底图内');
    }
  }

  private beginPinch(id: string): void {
    const target: SpaceItem | null = this.findItem(id);
    if (target === null) {
      return;
    }
    this.selectedId = id;
    this.pinchBase = SpaceItem.clone(target);
  }

  private onPinch(factor: number): void {
    if (this.pinchBase === null) {
      return;
    }
    const scaled: SpaceItem = LayoutEngine.resizeBy(this.pinchBase, factor, this.plate());
    this.replaceItem(scaled);
    this.refreshIssues();
  }

  private endPinch(): void {
    if (this.pinchBase === null) {
      return;
    }
    this.pinchBase = null;
    this.commit('缩放物件');
  }

  private async save(): Promise<void> {
    try {
      const data: SchemeData = new SchemeData(this.schemeId, this.schemeName, this.baseId,
        this.items, Date.now());
      await this.repo.save(data);
      await this.store.clearDraft(this.getHostContext());
      this.dirty = false;
      this.showToast('已保存到方案库');
    } catch (err) {
      this.showToast('保存失败：' + (err as Error).message);
    }
  }

  private async goBack(): Promise<void> {
    this.flushDraft();
    if (!this.dirty) {
      router.back();
      return;
    }
    const res: promptAction.ShowDialogSuccessResponse = await promptAction.showDialog({
      title: '退出编辑',
      message: '当前有未保存的修改，是否先保存到方案库？',
      buttons: [
        { text: '保存并退出', color: '#C9975B' },
        { text: '直接退出', color: '#5B534B' }
      ]
    });
    if (res.index === 0) {
      await this.save();
      router.back();
    } else {
      router.back();
    }
  }

  private showIssueDetail(): void {
    const conflicts: number = this.issues.conflicts.length;
    const outBounds: number = this.issues.outOfBoundsIds.length;
    let detail: string = '';
    if (outBounds > 0) {
      detail = detail + `越界物件 ${outBounds} 个（点"一键归位"可修复）`;
    }
    if (conflicts > 0) {
      if (detail.length > 0) {
        detail = detail + '；';
      }
      detail = detail + `明显重叠 ${conflicts} 处，重叠面积超过较小物件的 15%`;
    }
    promptAction.showDialog({
      title: '布局检查',
      message: detail.length > 0 ? detail : '当前布局没有发现问题',
      buttons: [{ text: '知道了', color: '#C9975B' }]
    });
  }

  private showToast(msg: string): void {
    this.toast = msg;
    if (this.toastTimer !== -1) {
      clearTimeout(this.toastTimer);
    }
    this.toastTimer = setTimeout(() => {
      this.toast = '';
    }, 2200);
  }

  @Builder
  toolButton(spec: ToolSpec) {
    Column({ space: 2 }) {
      Text(spec.symbol)
        .fontSize(16)
        .fontColor(spec.enabled ? '#3C332B' : '#C2BAAE')
      Text(spec.label)
        .fontSize(10)
        .fontColor(spec.enabled ? '#8A8175' : '#C2BAAE')
    }
    .width(52)
    .height(46)
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#FFFFFF')
    .borderRadius(10)
    .opacity(spec.enabled ? 1 : 0.6)
    .onClick(() => {
      if (spec.enabled) {
        spec.action();
      }
    })
  }

  @Builder
  paletteChip(def: ItemDef) {
    Column({ space: 4 }) {
      Stack() {
        Text(def.label.substring(0, 1))
          .fontSize(15)
          .fontColor('#FFFFFF')
          .fontWeight(FontWeight.Medium)
      }
      .width(38)
      .height(30)
      .borderRadius(6)
      .backgroundColor(def.color)

      Text(def.label)
        .fontSize(10)
        .fontColor('#5B534B')
    }
    .padding({ left: 6, right: 6, top: 8, bottom: 6 })
    .backgroundColor('#FFFFFF')
    .borderRadius(10)
    .onClick(() => this.addObject(def.kind))
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        // 顶部栏
        Row({ space: 10 }) {
          Text('‹')
            .fontSize(26)
            .fontColor('#3C332B')
            .width(28)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.goBack();
            })

          Column({ space: 2 }) {
            Text(this.schemeName)
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor('#2B2521')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.plate().name + ' · 网格 ' + this.plate().gridCm + 'cm')
              .fontSize(11)
              .fontColor('#8A8175')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Button('保存')
            .height(32)
            .fontSize(13)
            .backgroundColor(this.dirty ? '#C9975B' : '#DCD3C4')
            .fontColor('#FFFFFF')
            .onClick(() => {
              this.save();
            })
        }
        .width('100%')
        .padding({ left: 12, right: 16, top: 11, bottom: 9 })
        .backgroundColor('#FAF7F1')

        // 状态栏：物件数 / 冲突数 / 越界数
        Row({ space: 8 }) {
          Text('物件 ' + this.items.length)
            .fontSize(11)
            .fontColor('#5B534B')
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .backgroundColor('#FFFFFF')
            .borderRadius(8)
          Text('重叠 ' + this.issues.conflicts.length)
            .fontSize(11)
            .fontColor(this.issues.conflicts.length > 0 ? '#C0552C' : '#5B534B')
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .backgroundColor(this.issues.conflicts.length > 0 ? '#FCEBE2' : '#FFFFFF')
            .borderRadius(8)
          Text('越界 ' + this.issues.outOfBoundsIds.length)
            .fontSize(11)
            .fontColor(this.issues.outOfBoundsIds.length > 0 ? '#C0552C' : '#5B534B')
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .backgroundColor(this.issues.outOfBoundsIds.length > 0 ? '#FCEBE2' : '#FFFFFF')
            .borderRadius(8)
          Blank()
          Text(this.dirty ? '未保存' : '已保存')
            .fontSize(11)
            .fontColor(this.dirty ? '#C0552C' : '#7A8C5F')
        }
        .width('100%')
        .padding({ left: 14, right: 14, bottom: 6 })
        .onClick(() => this.showIssueDetail())

        // 画布
        Column() {
          Stack({ alignContent: Alignment.TopStart }) {
          Canvas(this.bgCtx)
            .width('100%')
            .height('100%')
            .onReady(() => {
              this.drawBackground();
            })
            .onClick(() => {
              this.selectedId = '';
            })

          if (this.loaded) {
            ForEach(this.sortedItems(), (item: SpaceItem) => {
              Stack({ alignContent: Alignment.TopEnd }) {
                Column({ space: 1 }) {
                  Text(item.label)
                    .fontSize(11)
                    .fontColor('#FFFFFF')
                    .fontWeight(FontWeight.Medium)
                    .maxLines(1)
                  Text(Math.round(item.w) + '×' + Math.round(item.h))
                    .fontSize(9)
                    .fontColor('rgba(255,255,255,0.85)')
                    .maxLines(1)
                }
                .width('100%')
                .height('100%')
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)

                if (this.issues.isConflicting(item.id)) {
                  Text('!')
                    .fontSize(10)
                    .fontColor('#FFFFFF')
                    .width(14)
                    .height(14)
                    .textAlign(TextAlign.Center)
                    .backgroundColor('#D9534F')
                    .borderRadius(7)
                    .margin(2)
                }
              }
              .width(item.w * this.pxPerCm)
              .height(item.h * this.pxPerCm)
              .position({
                x: this.offsetX + item.x * this.pxPerCm,
                y: this.offsetY + item.y * this.pxPerCm
              })
              .backgroundColor(Catalog.colorOf(item.kind))
              .borderRadius(5)
              .border({
                width: this.selectedId === item.id ? 2.5 : 1,
                color: this.selectedId === item.id ? '#FFFFFF'
                  : (this.issues.isConflicting(item.id) ? '#D9534F' : 'rgba(0,0,0,0.10)')
              })
              .shadow(this.selectedId === item.id ?
                { radius: 12, color: 'rgba(43,37,33,0.35)', offsetY: 3 } : { radius: 0, color: '#00000000' })
              .rotate({ angle: item.rot })
              .onClick(() => this.selectItem(item.id))
              .gesture(
                GestureGroup(GestureMode.Exclusive,
                  PanGesture({ fingers: 1, distance: 3 })
                    .onActionStart(() => this.beginDrag(item.id))
                    .onActionUpdate((event: GestureEvent) => this.onDrag(event.offsetX, event.offsetY))
                    .onActionEnd(() => this.endDrag())
                    .onActionCancel(() => this.endDrag()),
                  PinchGesture({ fingers: 2 })
                    .onActionStart(() => this.beginPinch(item.id))
                    .onActionUpdate((event: GestureEvent) => this.onPinch(event.scale))
                    .onActionEnd(() => this.endPinch())
                    .onActionCancel(() => this.endPinch())
                )
              )
            }, (item: SpaceItem) => item.id + '_' + item.z.toString() + '_' +
              Math.round(item.x).toString() + '_' + Math.round(item.y).toString() + '_' +
              Math.round(item.w).toString() + '_' + Math.round(item.h).toString() + '_' +
              item.rot.toString())
          }

          if (this.items.length === 0) {
            Column({ space: 6 }) {
              Text('画布空空如也')
                .fontSize(13)
                .fontColor('#9A9187')
              Text('点击下方物件栏的任意物件即可摆放到画布上')
                .fontSize(11)
                .fontColor('#B0A79A')
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .hitTestBehavior(HitTestMode.None)
          }
        }
        .width('100%')
        .aspectRatio(this.plate().wCm / this.plate().hCm)
        .borderRadius(14)
        .clip(true)
        .shadow({ radius: 10, color: 'rgba(120,100,70,0.10)', offsetY: 3 })
        .onAreaChange((oldValue: Area, newValue: Area) => {
          this.canvasW = newValue.width as number;
          this.canvasH = newValue.height as number;
          this.computeScale();
        })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ left: 12, right: 12 })

        // 选中物件信息
        if (this.selectedItem() !== null) {
          Row({ space: 10 }) {
            Text('已选中：' + (this.selectedItem() as SpaceItem).label)
              .fontSize(11)
              .fontColor('#5B534B')
            Text('尺寸 ' + Math.round((this.selectedItem() as SpaceItem).w) + '×' +
              Math.round((this.selectedItem() as SpaceItem).h) + 'cm')
              .fontSize(11)
              .fontColor('#8A8175')
            Text('旋转 ' + (this.selectedItem() as SpaceItem).rot + '°')
              .fontSize(11)
              .fontColor('#8A8175')
            Blank()
            Text('取消选中')
              .fontSize(11)
              .fontColor('#C9975B')
              .onClick(() => {
                this.selectedId = '';
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 6, bottom: 2 })
        }

        // 工具条
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center,
          space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
          this.toolButton({ label: '撤销', symbol: '↶', enabled: this.canUndo, action: () => this.undo() })
          this.toolButton({ label: '重做', symbol: '↷', enabled: this.canRedo, action: () => this.redo() })
          this.toolButton({
            label: '复制', symbol: '⧉', enabled: this.selectedId.length > 0,
            action: () => this.duplicateSelected()
          })
          this.toolButton({
            label: '删除', symbol: '⌫', enabled: this.selectedId.length > 0,
            action: () => this.deleteSelected()
          })
          this.toolButton({
            label: '置顶', symbol: '⬆', enabled: this.selectedId.length > 0,
            action: () => this.bringToFront()
          })
          this.toolButton({
            label: '左转15°', symbol: '⟲', enabled: this.selectedId.length > 0,
            action: () => this.rotateSelected(-15)
          })
          this.toolButton({
            label: '右转15°', symbol: '⟳', enabled: this.selectedId.length > 0,
            action: () => this.rotateSelected(15)
          })
          this.toolButton({
            label: '转90°', symbol: '↺', enabled: this.selectedId.length > 0,
            action: () => this.rotateSelected(90)
          })
          this.toolButton({
            label: '缩小', symbol: '－', enabled: this.selectedId.length > 0,
            action: () => this.resizeSelected(0.9)
          })
          this.toolButton({
            label: '放大', symbol: '＋', enabled: this.selectedId.length > 0,
            action: () => this.resizeSelected(1.1)
          })
          this.toolButton({
            label: '归位', symbol: '⌂', enabled: this.items.length > 0,
            action: () => this.fixAll()
          })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 6, bottom: 2 })

        // 物件栏
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center,
          space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
          ForEach(Catalog.ITEMS, (def: ItemDef) => {
            this.paletteChip(def)
          }, (def: ItemDef) => def.kind)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 2, bottom: 10 })
      }
      .width('100%')
      .height('100%')

      if (this.toast.length > 0) {
        Text(this.toast)
          .fontSize(12)
          .fontColor('#FFFFFF')
          .padding({ left: 14, right: 14, top: 9, bottom: 9 })
          .backgroundColor('rgba(43,37,33,0.88)')
          .borderRadius(18)
          .margin({ bottom: 120 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FAF7F1')
  }

  private sortedItems(): SpaceItem[] {
    const arr: SpaceItem[] = this.items.slice();
    arr.sort((a: SpaceItem, b: SpaceItem) => a.z - b.z);
    return arr;
  }
}
