import { describe, beforeAll, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { common } from '@kit.AbilityKit';
import { SchemeRepository } from '../../../main/ets/store/SchemeRepository';
import { SchemeData, SpaceItem } from '../../../main/ets/model/Types';
import { SchemeService } from '../../../main/ets/logic/SchemeService';
import { Catalog } from '../../../main/ets/model/Catalog';

export default function schemeRepositoryTest() {
  describe('schemeRepositoryTest', () => {
    let repo: SchemeRepository = new SchemeRepository();
    let context: common.UIAbilityContext;

    beforeAll(async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const appCtx: common.UIAbilityContext = delegator.getAppContext() as common.UIAbilityContext;
      console.info('[SpaceForgeTest] dbDir=' + appCtx.databaseDir);
      let ctx: common.UIAbilityContext = appCtx;
      try {
        // 测试进程里的 ApplicationContext 缺少 stageMode 参数，RDB 会报 Illegal context，
        // 因此先拉起主 Ability，改用它的 UIAbilityContext 初始化数据库
        await delegator.startAbility({
          bundleName: 'com.ss.spaceforge',
          abilityName: 'EntryAbility',
          moduleName: 'entry'
        });
        const top = await delegator.getCurrentTopAbility();
        if (top !== undefined && top.context !== undefined) {
          ctx = top.context as common.UIAbilityContext;
          console.info('[SpaceForgeTest] use UIAbilityContext');
        }
      } catch (err) {
        console.info('[SpaceForgeTest] top ability failed: ' + (err as Error).message);
      }
      context = ctx;
      await repo.init(context);
    });

    // TC-25 正常：保存后能按 id 读回，字段与物件数量一致
    it('TC25_save_and_find', 0, async () => {
      const scheme: SchemeData = SchemeService.newScheme('RDB往返测试', 'dorm');
      SchemeService.addItem(scheme, 'bed', Catalog.findPlate('dorm'));
      SchemeService.addItem(scheme, 'desk', Catalog.findPlate('dorm'));
      await repo.save(scheme);
      const loaded: SchemeData | null = await repo.findById(scheme.id);
      expect(loaded !== null).assertTrue();
      const data: SchemeData = loaded as SchemeData;
      expect(data.name).assertEqual('RDB往返测试');
      expect(data.baseId).assertEqual('dorm');
      expect(data.items.length).assertEqual(2);
      expect(data.items[0].kind).assertEqual('bed');
      await repo.remove(scheme.id);
    });

    // TC-26 正常：列表按更新时间倒序返回全部方案
    it('TC26_load_all_ordered', 0, async () => {
      const older: SchemeData = SchemeService.newScheme('较早方案', 'booth');
      older.updatedAt = Date.now() - 10000;
      await repo.save(older);
      const newer: SchemeData = SchemeService.newScheme('较新方案', 'booth');
      newer.updatedAt = Date.now();
      await repo.save(newer);
      const list: SchemeData[] = await repo.loadAll();
      expect(list.length >= 2).assertTrue();
      expect(list[0].updatedAt >= list[1].updatedAt).assertTrue();
      await repo.remove(older.id);
      await repo.remove(newer.id);
    });

    // TC-27 正常：重命名后数据库中的名称同步更新
    it('TC27_rename', 0, async () => {
      const scheme: SchemeData = SchemeService.newScheme('原名', 'studio');
      await repo.save(scheme);
      await repo.rename(scheme.id, '新名字');
      const loaded: SchemeData | null = await repo.findById(scheme.id);
      expect((loaded as SchemeData).name).assertEqual('新名字');
      await repo.remove(scheme.id);
    });

    // TC-28 边界：删除不存在的方案返回 0 行，且查询为空
    it('TC28_remove_missing_returns_zero', 0, async () => {
      const affected: number = await repo.remove('not-exist-id-001');
      expect(affected).assertEqual(0);
      const loaded: SchemeData | null = await repo.findById('not-exist-id-001');
      expect(loaded === null).assertTrue();
    });

    // TC-29 边界：空方案（0 个物件）也能保存并原样读回
    it('TC29_save_empty_items', 0, async () => {
      const scheme: SchemeData = SchemeService.newScheme('空方案', 'booth');
      await repo.save(scheme);
      const loaded: SchemeData | null = await repo.findById(scheme.id);
      expect((loaded as SchemeData).items.length).assertEqual(0);
      await repo.remove(scheme.id);
    });

    // TC-30 正常：统计总数与新增结果一致
    it('TC30_count_matches', 0, async () => {
      const before: number = await repo.count();
      const scheme: SchemeData = SchemeService.newScheme('计数测试', 'dorm');
      await repo.save(scheme);
      const after: number = await repo.count();
      expect(after).assertEqual(before + 1);
      await repo.remove(scheme.id);
    });
  });
}
