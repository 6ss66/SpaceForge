/**
 * 空间造物局 - 编辑草稿与最近打开记录（Preferences）
 * 用于进程被杀后恢复未保存的编辑现场
 */
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { SpaceItem } from '../model/Types';
import { ItemCodec } from '../logic/Codec';

export class EditorDraft {
  schemeId: string;
  schemeName: string;
  baseId: string;
  items: SpaceItem[];
  savedAt: number;

  constructor(schemeId: string, schemeName: string, baseId: string, items: SpaceItem[], savedAt: number) {
    this.schemeId = schemeId;
    this.schemeName = schemeName;
    this.baseId = baseId;
    this.items = items;
    this.savedAt = savedAt;
  }
}

interface DraftJson {
  schemeId: string;
  schemeName: string;
  baseId: string;
  itemsJson: string;
  savedAt: number;
}

const PREF_NAME: string = 'space_forge_editor';
const KEY_DRAFT: string = 'draft';
const KEY_LAST_SCHEME: string = 'last_scheme_id';

export class EditorStateStore {
  private pref: preferences.Preferences | null = null;

  async init(context: common.UIAbilityContext): Promise<void> {
    if (this.pref !== null) {
      return;
    }
    this.pref = await preferences.getPreferences(context, PREF_NAME);
  }

  private async ensure(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    if (this.pref === null) {
      await this.init(context);
    }
    if (this.pref === null) {
      throw new Error('偏好存储初始化失败');
    }
    return this.pref;
  }

  /** 保存编辑草稿（每次布局变更后调用） */
  async saveDraft(context: common.UIAbilityContext, draft: EditorDraft): Promise<void> {
    const pref: preferences.Preferences = await this.ensure(context);
    const payload: DraftJson = {
      schemeId: draft.schemeId,
      schemeName: draft.schemeName,
      baseId: draft.baseId,
      itemsJson: ItemCodec.encode(draft.items),
      savedAt: draft.savedAt
    };
    await pref.put(KEY_DRAFT, JSON.stringify(payload));
    await pref.put(KEY_LAST_SCHEME, draft.schemeId);
    await pref.flush();
  }

  /** 读取草稿，没有则为 null */
  async loadDraft(context: common.UIAbilityContext): Promise<EditorDraft | null> {
    const pref: preferences.Preferences = await this.ensure(context);
    const raw: preferences.ValueType = await pref.get(KEY_DRAFT, '');
    const text: string = raw as string;
    if (text.length === 0) {
      return null;
    }
    const payload: DraftJson = JSON.parse(text) as DraftJson;
    return new EditorDraft(payload.schemeId, payload.schemeName, payload.baseId,
      ItemCodec.decode(payload.itemsJson), payload.savedAt);
  }

  /** 清除草稿（方案保存成功后调用） */
  async clearDraft(context: common.UIAbilityContext): Promise<void> {
    const pref: preferences.Preferences = await this.ensure(context);
    await pref.delete(KEY_DRAFT);
    await pref.flush();
  }

  /** 记录最近打开的方案 id */
  async setLastScheme(context: common.UIAbilityContext, id: string): Promise<void> {
    const pref: preferences.Preferences = await this.ensure(context);
    await pref.put(KEY_LAST_SCHEME, id);
    await pref.flush();
  }

  /** 读取最近打开的方案 id；没有则返回空串 */
  async getLastScheme(context: common.UIAbilityContext): Promise<string> {
    const pref: preferences.Preferences = await this.ensure(context);
    const value: preferences.ValueType = await pref.get(KEY_LAST_SCHEME, '');
    return value as string;
  }
}
