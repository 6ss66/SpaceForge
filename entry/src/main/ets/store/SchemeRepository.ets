/**
 * 空间造物局 - 方案库 RDB 持久化
 * 表结构：schemes(id, name, base_id, items_json, updated_at)
 */
import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { SchemeData } from '../model/Types';
import { ItemCodec } from '../logic/Codec';

const CREATE_TABLE_SQL: string = 'CREATE TABLE IF NOT EXISTS schemes (' +
  'id TEXT PRIMARY KEY, ' +
  'name TEXT NOT NULL, ' +
  'base_id TEXT NOT NULL, ' +
  'items_json TEXT NOT NULL, ' +
  'updated_at INTEGER NOT NULL)';

export class SchemeRepository {
  private store: relationalStore.RdbStore | null = null;

  /** 初始化数据库（幂等，可重复调用） */
  async init(context: common.UIAbilityContext): Promise<void> {
    if (this.store !== null) {
      return;
    }
    const config: relationalStore.StoreConfig = {
      name: 'space_forge.db',
      securityLevel: relationalStore.SecurityLevel.S2
    };
    const store: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
    await store.executeSql(CREATE_TABLE_SQL);
    this.store = store;
  }

  private requireStore(): relationalStore.RdbStore {
    if (this.store === null) {
      throw new Error('数据库尚未初始化');
    }
    return this.store;
  }

  /** 保存（覆盖同 id 记录） */
  async save(data: SchemeData): Promise<void> {
    const store: relationalStore.RdbStore = this.requireStore();
    const bucket: relationalStore.ValuesBucket = {
      'id': data.id,
      'name': data.name,
      'base_id': data.baseId,
      'items_json': ItemCodec.encode(data.items),
      'updated_at': data.updatedAt
    };
    await store.insert('schemes', bucket, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
  }

  /** 查询全部方案，按更新时间倒序 */
  async loadAll(): Promise<SchemeData[]> {
    const store: relationalStore.RdbStore = this.requireStore();
    const resultSet: relationalStore.ResultSet =
      await store.querySql('SELECT id, name, base_id, items_json, updated_at FROM schemes ORDER BY updated_at DESC', []);
    const list: SchemeData[] = [];
    while (resultSet.goToNextRow()) {
      const id: string = resultSet.getString(resultSet.getColumnIndex('id'));
      const name: string = resultSet.getString(resultSet.getColumnIndex('name'));
      const baseId: string = resultSet.getString(resultSet.getColumnIndex('base_id'));
      const itemsJson: string = resultSet.getString(resultSet.getColumnIndex('items_json'));
      const updatedAt: number = resultSet.getLong(resultSet.getColumnIndex('updated_at'));
      list.push(new SchemeData(id, name, baseId, ItemCodec.decode(itemsJson), updatedAt));
    }
    resultSet.close();
    return list;
  }

  /** 按 id 查询单份方案 */
  async findById(id: string): Promise<SchemeData | null> {
    const store: relationalStore.RdbStore = this.requireStore();
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('schemes');
    predicates.equalTo('id', id);
    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    let data: SchemeData | null = null;
    if (resultSet.goToNextRow()) {
      const name: string = resultSet.getString(resultSet.getColumnIndex('name'));
      const baseId: string = resultSet.getString(resultSet.getColumnIndex('base_id'));
      const itemsJson: string = resultSet.getString(resultSet.getColumnIndex('items_json'));
      const updatedAt: number = resultSet.getLong(resultSet.getColumnIndex('updated_at'));
      data = new SchemeData(id, name, baseId, ItemCodec.decode(itemsJson), updatedAt);
    }
    resultSet.close();
    return data;
  }

  /** 重命名 */
  async rename(id: string, newName: string): Promise<void> {
    const store: relationalStore.RdbStore = this.requireStore();
    const bucket: relationalStore.ValuesBucket = {
      'name': newName,
      'updated_at': Date.now()
    };
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('schemes');
    predicates.equalTo('id', id);
    await store.update(bucket, predicates);
  }

  /** 删除方案，返回删除条数 */
  async remove(id: string): Promise<number> {
    const store: relationalStore.RdbStore = this.requireStore();
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('schemes');
    predicates.equalTo('id', id);
    return await store.delete(predicates);
  }

  /** 统计方案总数 */
  async count(): Promise<number> {
    const store: relationalStore.RdbStore = this.requireStore();
    const resultSet: relationalStore.ResultSet = await store.querySql('SELECT COUNT(*) AS total FROM schemes', []);
    let total: number = 0;
    if (resultSet.goToNextRow()) {
      total = resultSet.getLong(resultSet.getColumnIndex('total'));
    }
    resultSet.close();
    return total;
  }
}
