/**
 * 空间造物局 - 方案库首页
 * 职责：选择底图新建方案、方案列表预览、重命名/删除、打开继续编辑、恢复上次编辑
 */
import { router, promptAction, LengthMetrics } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { BasePlate, SchemeData } from '../model/Types';
import { Catalog } from '../model/Catalog';
import { SchemeRepository } from '../store/SchemeRepository';
import { EditorStateStore, EditorDraft } from '../store/EditorStateStore';
import { SchemeService } from '../logic/SchemeService';
import { ThumbView } from '../view/ThumbView';
import { NameDialog } from '../view/NameDialog';

function pad2(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString();
}

function formatTime(ts: number): string {
  if (ts <= 0) {
    return '刚刚';
  }
  const d: Date = new Date(ts);
  return `${d.getMonth() + 1}月${d.getDate()}日 ${pad2(d.getHours())}:${pad2(d.getMinutes())}`;
}

@Entry
@Component
struct Index {
  @State schemes: SchemeData[] = [];
  @State draft: EditorDraft | null = null;
  @State loading: boolean = true;
  @State toast: string = '';
  private repo: SchemeRepository = new SchemeRepository();
  private store: EditorStateStore = new EditorStateStore();
  private pendingPlateId: string = 'dorm';
  private renameTargetId: string = '';
  private renameTargetName: string = '';
  private toastTimer: number = -1;

  private createDialog: CustomDialogController = new CustomDialogController({
    builder: NameDialog({
      title: '新建方案',
      hint: '例如：四人间靠窗床位',
      validator: (value: string): string => this.checkName(value, ''),
      onSubmit: (value: string): void => {
        this.createScheme(value);
      }
    }),
    autoCancel: true,
    alignment: DialogAlignment.Center
  });

  private renameDialog: CustomDialogController = new CustomDialogController({
    builder: NameDialog({
      title: '重命名方案',
      initial: '',
      hint: '输入新的方案名称',
      validator: (value: string): string => this.checkName(value, this.renameTargetId),
      onSubmit: (value: string): void => {
        this.renameScheme(value);
      }
    }),
    autoCancel: true,
    alignment: DialogAlignment.Center
  });

  aboutToAppear(): void {
    this.bootstrap();
  }

  onPageShow(): void {
    this.reloadSchemes();
  }

  private getHostContext(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private async bootstrap(): Promise<void> {
    try {
      const context: common.UIAbilityContext = this.getHostContext();
      await this.repo.init(context);
      await this.store.init(context);
      this.draft = await this.store.loadDraft(context);
      await this.reloadSchemes();
    } catch (err) {
      this.showToast('数据初始化失败：' + (err as Error).message);
      this.loading = false;
    }
  }

  private async reloadSchemes(): Promise<void> {
    try {
      const list: SchemeData[] = await this.repo.loadAll();
      this.schemes = list;
    } catch (err) {
      this.showToast('读取方案失败：' + (err as Error).message);
    }
    this.loading = false;
  }

  /** 名称校验：空名、超长、重名都给出具体提示 */
  private checkName(raw: string, skipId: string): string {
    try {
      const existing: string[] = [];
      for (let i = 0; i < this.schemes.length; i++) {
        if (this.schemes[i].id !== skipId) {
          existing.push(this.schemes[i].name);
        }
      }
      SchemeService.validateName(raw, existing);
      return '';
    } catch (err) {
      return (err as Error).message;
    }
  }

  private createScheme(name: string): void {
    const scheme: SchemeData = SchemeService.newScheme(name, this.pendingPlateId);
    const context: common.UIAbilityContext = this.getHostContext();
    this.repo.save(scheme).then(() => {
      this.reloadSchemes();
      this.store.setLastScheme(context, scheme.id);
      router.pushUrl({ url: 'pages/Editor', params: { schemeId: scheme.id } });
    }).catch((err: Error) => {
      this.showToast('新建失败：' + err.message);
    });
  }

  private renameScheme(name: string): void {
    this.repo.rename(this.renameTargetId, name).then(() => {
      this.reloadSchemes();
      this.showToast('已重命名为「' + name + '」');
    }).catch((err: Error) => {
      this.showToast('重命名失败：' + err.message);
    });
  }

  private openScheme(id: string): void {
    this.store.setLastScheme(this.getHostContext(), id);
    router.pushUrl({ url: 'pages/Editor', params: { schemeId: id } });
  }

  private showSchemeMenu(scheme: SchemeData): void {
    promptAction.showDialog({
      title: scheme.name,
      message: '选择要执行的操作',
      buttons: [
        { text: '重命名', color: '#8A7A66' },
        { text: '删除', color: '#D9534F' }
      ]
    }).then((res: promptAction.ShowDialogSuccessResponse) => {
      if (res.index === 0) {
        this.renameTargetId = scheme.id;
        this.renameTargetName = scheme.name;
        this.renameDialog = new CustomDialogController({
          builder: NameDialog({
            title: '重命名方案',
            initial: this.renameTargetName,
            hint: '输入新的方案名称',
            validator: (value: string): string => this.checkName(value, this.renameTargetId),
            onSubmit: (value: string): void => {
              this.renameScheme(value);
            }
          }),
          autoCancel: true,
          alignment: DialogAlignment.Center
        });
        this.renameDialog.open();
      } else if (res.index === 1) {
        this.confirmDelete(scheme);
      }
    });
  }

  private confirmDelete(scheme: SchemeData): void {
    promptAction.showDialog({
      title: '删除方案',
      message: `确定删除「${scheme.name}」吗？删除后不可恢复。`,
      buttons: [
        { text: '取消', color: '#5B534B' },
        { text: '删除', color: '#D9534F' }
      ]
    }).then((res: promptAction.ShowDialogSuccessResponse) => {
      if (res.index === 1) {
        this.repo.remove(scheme.id).then(() => {
          this.reloadSchemes();
          this.showToast('已删除「' + scheme.name + '」');
        }).catch((err: Error) => {
          this.showToast('删除失败：' + err.message);
        });
      }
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
  plateChip(plate: BasePlate) {
    Column({ space: 4 }) {
      Text(plate.name)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor('#2B2521')
      Text(plate.tag)
        .fontSize(11)
        .fontColor('#8A8175')
    }
    .padding({ left: 14, right: 14, top: 10, bottom: 10 })
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .border({ width: 1, color: '#E7E0D4' })
    .onClick(() => {
      this.pendingPlateId = plate.id;
      this.createDialog.open();
    })
  }

  @Builder
  schemeCard(scheme: SchemeData) {
    Row({ space: 12 }) {
      Stack() {
        ThumbView({ plateId: scheme.baseId, itemsJson: JSON.stringify(scheme.items) })
          .width('100%')
          .height('100%')
      }
      .width(104)
      .height(78)
      .borderRadius(10)
      .clip(true)
      .backgroundColor('#EFEAE1')

      Column({ space: 6 }) {
        Text(scheme.name)
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor('#2B2521')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(Catalog.findPlate(scheme.baseId).name + ' · ' + SchemeService.summary(scheme, Catalog.findPlate(scheme.baseId)))
          .fontSize(12)
          .fontColor('#8A8175')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('更新于 ' + formatTime(scheme.updatedAt))
          .fontSize(11)
          .fontColor('#B0A79A')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('›')
        .fontSize(20)
        .fontColor('#C9BFB0')
    }
    .width('100%')
    .padding(12)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .shadow({ radius: 8, color: 'rgba(120,100,70,0.08)', offsetY: 3 })
    .onClick(() => this.openScheme(scheme.id))
    .gesture(LongPressGesture().onAction(() => {
      this.showSchemeMenu(scheme);
    }))
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        // 顶部标题
        Column({ space: 4 }) {
          Text('空间造物局')
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor('#2B2521')
          Text('选底图、摆物件、存方案 —— 二维空间设计工作台')
            .fontSize(12)
            .fontColor('#8A8175')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 20, right: 20, top: 18, bottom: 12 })

        // 新建入口
        Column({ space: 8 }) {
          Text('新建方案 · 选择底图')
            .fontSize(13)
            .fontColor('#5B534B')
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(10), cross: LengthMetrics.vp(10) } }) {
            ForEach(Catalog.PLATES, (plate: BasePlate) => {
              this.plateChip(plate)
            }, (plate: BasePlate) => plate.id)
          }
          .width('100%')
          .padding({ right: 12 })
        }
        .padding({ left: 20, right: 8, bottom: 14 })

        // 草稿恢复提示
        if (this.draft !== null && this.draft.schemeName.length > 0) {
          Row({ space: 8 }) {
            Text('⏱')
              .fontSize(14)
            Text('上次编辑「' + this.draft.schemeName + '」有未保存改动，点击继续')
              .fontSize(12)
              .fontColor('#7A5B2E')
              .layoutWeight(1)
            Text('恢复 ›')
              .fontSize(12)
              .fontColor('#C9975B')
          }
          .width('100%')
          .padding(12)
          .margin({ left: 20, right: 20, bottom: 12 })
          .backgroundColor('#FBF1DF')
          .borderRadius(12)
          .onClick(() => {
            if (this.draft !== null) {
              this.openScheme(this.draft.schemeId);
            }
          })
        }

        // 方案库列表
        Row() {
          Text('方案库')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#2B2521')
          Blank()
          Text(this.schemes.length + ' 份')
            .fontSize(12)
            .fontColor('#8A8175')
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 4, bottom: 8 })

        if (this.loading) {
          Column() {
            LoadingProgress()
              .width(32)
              .height(32)
              .color('#C9975B')
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.schemes.length === 0) {
          Column({ space: 8 }) {
            Text('还没有方案')
              .fontSize(15)
              .fontColor('#5B534B')
            Text('选择上方任意底图即可创建第一份空间方案')
              .fontSize(12)
              .fontColor('#9A9187')
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          List({ space: 12 }) {
            ForEach(this.schemes, (scheme: SchemeData) => {
              ListItem() {
                this.schemeCard(scheme)
              }
            }, (scheme: SchemeData) => scheme.id + scheme.updatedAt.toString())
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 20, right: 20 })
          .scrollBar(BarState.Off)
        }
      }
      .width('100%')
      .height('100%')

      if (this.toast.length > 0) {
        Text(this.toast)
          .fontSize(13)
          .fontColor('#FFFFFF')
          .padding({ left: 16, right: 16, top: 10, bottom: 10 })
          .backgroundColor('rgba(43,37,33,0.88)')
          .borderRadius(20)
          .margin({ bottom: 28 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FAF7F1')
  }
}
