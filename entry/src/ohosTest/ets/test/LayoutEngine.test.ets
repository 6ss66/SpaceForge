import { describe, it, expect } from '@ohos/hypium';
import { BasePlate, SpaceItem } from '../../../main/ets/model/Types';
import { Catalog } from '../../../main/ets/model/Catalog';
import { LayoutEngine } from '../../../main/ets/logic/LayoutEngine';
import { LayoutHistory } from '../../../main/ets/logic/LayoutHistory';
import { SchemeService } from '../../../main/ets/logic/SchemeService';
import { ItemCodec } from '../../../main/ets/logic/Codec';
import { SchemeData } from '../../../main/ets/model/Types';

function makeItem(id: string, x: number, y: number, w: number, h: number, rot: number): SpaceItem {
  return new SpaceItem(id, 'desk', '书桌', x, y, w, h, rot, 1);
}

export default function layoutEngineTest() {
  describe('layoutEngineTest', () => {
    const plate: BasePlate = Catalog.findPlate('dorm');

    // TC-01 正常：底图内的物件不会被夹紧移动
    it('TC01_move_inside_keeps_position', 0, () => {
      const item: SpaceItem = makeItem('a', 100, 100, 100, 60, 0);
      const moved: SpaceItem = LayoutEngine.moveTo(item, 150, 120, plate);
      expect(moved.x).assertEqual(150);
      expect(moved.y).assertEqual(120);
      expect(LayoutEngine.isInside(moved, plate)).assertTrue();
      expect(moved.id).assertEqual('a');
    });

    // TC-02 边界：向左拖出画布后被贴边（x 恰为 0）
    it('TC02_move_out_of_bounds_clamped', 0, () => {
      const item: SpaceItem = makeItem('b', 20, 100, 100, 60, 0);
      const moved: SpaceItem = LayoutEngine.moveTo(item, -80, 100, plate);
      expect(moved.x).assertEqual(0);
      expect(moved.y).assertEqual(100);
      expect(LayoutEngine.isInside(moved, plate)).assertTrue();
    });

    // TC-03 边界：右下角越界被贴到 400*350 底图边界
    it('TC03_move_right_bottom_clamped', 0, () => {
      const item: SpaceItem = makeItem('c', 0, 0, 100, 60, 0);
      const moved: SpaceItem = LayoutEngine.moveTo(item, 9999, 9999, plate);
      expect(moved.x).assertEqual(plate.wCm - 100);
      expect(moved.y).assertEqual(plate.hCm - 60);
    });

    // TC-04 正常：重叠面积占比计算
    it('TC04_overlap_ratio_normal', 0, () => {
      const a: SpaceItem = makeItem('a', 0, 0, 100, 100, 0);
      const b: SpaceItem = makeItem('b', 20, 20, 100, 100, 0);
      const ratio: number = LayoutEngine.overlapRatio(a, b);
      expect(Math.round(ratio * 100)).assertEqual(64);
    });

    // TC-05 正常：完全分离的两个物件重叠率为 0
    it('TC05_no_overlap_ratio_zero', 0, () => {
      const a: SpaceItem = makeItem('a', 0, 0, 100, 100, 0);
      const b: SpaceItem = makeItem('b', 200, 200, 100, 100, 0);
      expect(LayoutEngine.overlapRatio(a, b)).assertEqual(0);
    });

    // TC-06 边界：重叠率低于 15% 阈值时不产生冲突
    it('TC06_overlap_below_threshold', 0, () => {
      const a: SpaceItem = makeItem('a', 0, 0, 100, 100, 0);
      const b: SpaceItem = makeItem('b', 95, 0, 100, 100, 0); // 5% 重叠
      expect(LayoutEngine.findConflicts([a, b], LayoutEngine.OVERLAP_RATIO).length).assertEqual(0);
    });

    // TC-07 正常：明显重叠被检出，且冲突对象 id 正确
    it('TC07_conflict_detected', 0, () => {
      const a: SpaceItem = makeItem('a', 0, 0, 100, 100, 0);
      const b: SpaceItem = makeItem('b', 30, 30, 100, 100, 0);
      const conflicts = LayoutEngine.findConflicts([a, b], LayoutEngine.OVERLAP_RATIO);
      expect(conflicts.length).assertEqual(1);
      expect(conflicts[0].aId).assertEqual('a');
      expect(conflicts[0].bId).assertEqual('b');
    });

    // TC-08 边界：旋转角度规范化
    it('TC08_normalize_rotation', 0, () => {
      expect(LayoutEngine.normalizeRotation(-90)).assertEqual(270);
      expect(LayoutEngine.normalizeRotation(370)).assertEqual(10);
      expect(LayoutEngine.normalizeRotation(360)).assertEqual(0);
      expect(LayoutEngine.normalizeRotation(725)).assertEqual(5);
    });

    // TC-09 边界：缩放不超过最小边长 20cm
    it('TC09_resize_min_limit', 0, () => {
      const item: SpaceItem = makeItem('d', 100, 100, 100, 60, 0);
      const small: SpaceItem = LayoutEngine.resizeBy(item, 0.01, plate);
      expect(small.w).assertEqual(LayoutEngine.MIN_SIDE);
      expect(small.h).assertEqual(LayoutEngine.MIN_SIDE);
    });

    // TC-10 边界：缩放不超过最大边长 400cm
    it('TC10_resize_max_limit', 0, () => {
      const item: SpaceItem = makeItem('e', 100, 100, 200, 100, 0);
      const big: SpaceItem = LayoutEngine.resizeBy(item, 10, plate);
      expect(big.w).assertEqual(LayoutEngine.MAX_SIDE);
      expect(LayoutEngine.isInside(big, plate)).assertTrue();
    });

    // TC-11 异常：缩放比例非法时抛出异常
    it('TC11_resize_invalid_factor_throws', 0, () => {
      const item: SpaceItem = makeItem('f', 100, 100, 100, 60, 0);
      let thrown: string = '';
      try {
        LayoutEngine.resizeBy(item, 0, plate);
      } catch (err) {
        thrown = (err as Error).message;
      }
      expect(thrown).assertContain('缩放比例必须大于 0');
    });

    // TC-12 正常：旋转后外接矩形仍在底图内，旋转角度正确
    it('TC12_rotate_keeps_inside', 0, () => {
      const item: SpaceItem = makeItem('g', 150, 150, 100, 60, 0);
      const rotated: SpaceItem = LayoutEngine.rotateBy(item, 90, plate);
      expect(rotated.rot).assertEqual(90);
      expect(LayoutEngine.isInside(rotated, plate)).assertTrue();
    });

    // TC-13 异常：方案名称为空时抛异常
    it('TC13_name_empty_throws', 0, () => {
      let thrown: string = '';
      try {
        SchemeService.validateName('   ', []);
      } catch (err) {
        thrown = (err as Error).message;
      }
      expect(thrown).assertContain('不能为空');
    });

    // TC-14 边界：方案名称超过 20 字符抛异常，正好 20 字符通过
    it('TC14_name_length_boundary', 0, () => {
      let thrown: string = '';
      try {
        SchemeService.validateName('一二三四五六七八九十一二三四五六七八九十一', []);
      } catch (err) {
        thrown = (err as Error).message;
      }
      expect(thrown).assertContain('不能超过');
      const ok: string = SchemeService.validateName('一二三四五六七八九十一二三四五六七八九十', []);
      expect(ok.length).assertEqual(20);
    });

    // TC-15 异常：重名方案被拒绝
    it('TC15_duplicate_name_throws', 0, () => {
      let thrown: string = '';
      try {
        SchemeService.validateName('宿舍A方案', ['宿舍A方案']);
      } catch (err) {
        thrown = (err as Error).message;
      }
      expect(thrown).assertContain('同名');
    });

    // TC-16 异常：添加未知物件类型抛异常
    it('TC16_add_unknown_kind_throws', 0, () => {
      const scheme: SchemeData = SchemeService.newScheme('测试方案', 'dorm');
      let thrown: string = '';
      try {
        SchemeService.addItem(scheme, 'rocket', plate);
      } catch (err) {
        thrown = (err as Error).message;
      }
      expect(thrown).assertContain('未知的物件类型');
    });

    // TC-17 正常：添加物件自动寻找空位且互不重叠
    it('TC17_add_items_no_overlap', 0, () => {
      const scheme: SchemeData = SchemeService.newScheme('自动排布', 'booth');
      const booth: BasePlate = Catalog.findPlate('booth');
      const first: SpaceItem = SchemeService.addItem(scheme, 'desk', booth);
      const second: SpaceItem = SchemeService.addItem(scheme, 'desk', booth);
      expect(scheme.items.length).assertEqual(2);
      expect(LayoutEngine.overlapRatio(first, second) < LayoutEngine.OVERLAP_RATIO).assertTrue();
    });

    // TC-18 边界：达到 40 个物件上限后再添加抛异常
    it('TC18_max_items_limit', 0, () => {
      const scheme: SchemeData = SchemeService.newScheme('上限测试', 'studio');
      const studio: BasePlate = Catalog.findPlate('studio');
      while (scheme.items.length < SchemeService.MAX_ITEMS) {
        SchemeService.addItem(scheme, 'chair', studio);
      }
      expect(scheme.items.length).assertEqual(SchemeService.MAX_ITEMS);
      let thrown: string = '';
      try {
        SchemeService.addItem(scheme, 'chair', studio);
      } catch (err) {
        thrown = (err as Error).message;
      }
      expect(thrown).assertContain('最多摆放');
    });

    // TC-19 正常：撤销/重做指针状态
    it('TC19_history_undo_redo', 0, () => {
      const history: LayoutHistory = new LayoutHistory('S0', 10);
      expect(history.record('S1')).assertTrue();
      expect(history.record('S2')).assertTrue();
      expect(history.canUndo()).assertTrue();
      expect(history.canRedo()).assertFalse();
      expect(history.undo()).assertEqual('S1');
      expect(history.undo()).assertEqual('S0');
      expect(history.canUndo()).assertFalse();
      expect(history.redo()).assertEqual('S1');
      expect(history.redo()).assertEqual('S2');
      expect(history.current()).assertEqual('S2');
    });

    // TC-20 边界：新操作会清空重做分支
    it('TC20_history_branch_cleared', 0, () => {
      const history: LayoutHistory = new LayoutHistory('S0', 10);
      history.record('S1');
      history.record('S2');
      history.undo();
      expect(history.canRedo()).assertTrue();
      history.record('S3');
      expect(history.canRedo()).assertFalse();
      expect(history.size()).assertEqual(3);
      expect(history.current()).assertEqual('S3');
    });

    // TC-21 边界：历史容量超过上限时丢弃最旧快照
    it('TC21_history_capacity_trim', 0, () => {
      const history: LayoutHistory = new LayoutHistory('S0', 3);
      history.record('S1');
      history.record('S2');
      history.record('S3');
      expect(history.size()).assertEqual(3);
      // 容量为 3 时最早的状态 S0 被裁掉，指针落在最新状态 S3 上
      expect(history.undo()).assertEqual('S2');
      expect(history.undo()).assertEqual('S1');
      expect(history.canUndo()).assertFalse();
    });

    // TC-22 异常：无可撤销操作时 undo 抛异常
    it('TC22_history_undo_empty_throws', 0, () => {
      const history: LayoutHistory = new LayoutHistory('S0', 5);
      let thrown: string = '';
      try {
        history.undo();
      } catch (err) {
        thrown = (err as Error).message;
      }
      expect(thrown).assertContain('没有可撤销的操作');
    });

    // TC-23 正常：序列化解码保持字段一致
    it('TC23_codec_roundtrip', 0, () => {
      const items: SpaceItem[] = [makeItem('x1', 12.5, 30, 90, 200, 45)];
      const decoded: SpaceItem[] = ItemCodec.decode(ItemCodec.encode(items));
      expect(decoded.length).assertEqual(1);
      expect(decoded[0].id).assertEqual('x1');
      expect(decoded[0].x).assertEqual(12.5);
      expect(decoded[0].rot).assertEqual(45);
      expect(decoded[0].w).assertEqual(90);
    });

    // TC-24 异常：非法 JSON 解码时抛出异常
    it('TC24_codec_bad_json_throws', 0, () => {
      let thrown: boolean = false;
      try {
        ItemCodec.decode('not-a-json');
      } catch (err) {
        thrown = true;
      }
      expect(thrown).assertTrue();
    });
  });
}

