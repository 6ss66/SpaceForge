# 空间造物局 SpaceForge

《鸿蒙高级应用开发工程师认证》期末大作业 · 主题二「交互式空间布置与方案编辑 App」。

在二维画布上为宿舍 / 社团展位 / 小型活动空间摆放物件，实时检查越界与重叠，支持撤销重做、方案命名保存与冷启动恢复。独立完成，ArkTS + ArkUI，无第三方依赖、无网络请求。

## 功能

- **三种底图**：宿舍 4.0 × 3.5 m、社团展位 6.0 × 3.0 m、活动空间 8.0 × 5.0 m，都绘制墙体、门洞、窗、舞台与 0.5 m 网格。
- **八种物件**：单人床、书桌、椅子、衣柜、置物架、绿植、落地灯、地毯，各自有默认尺寸与颜色。
- **编辑操作**：点击物件栏添加（自动找空位）、单击选中、拖动移动、双指捏合缩放、旋转 90°、删除、置顶。
- **边界反馈**：拖动越界被夹回画布并弹出 toast；一键归位把所有物件拉回合法区域。
- **重叠检测**：重叠面积 / 较小物件面积 ≥ 15% 记为冲突，冲突物件红框 + 红色「!」角标，顶部显示冲突数。
- **撤销重做**：快照栈，容量 60，新操作自动截断重做分支，按钮实时置灰。
- **方案管理**：命名新建（空 / 超 20 字 / 重名均有提示）、列表缩略图预览、摘要「N 个物件 · 无冲突」、继续编辑、长按重命名与删除。
- **持久化**：方案存 RDB（`space_forge.db` 表 `schemes`），编辑草稿存 Preferences（防抖 700 ms），杀进程重启后方案列表与未保存编辑都能恢复。

## 开发环境

| 项 | 版本 |
| --- | --- |
| DevEco Studio | 5.0.5 |
| HarmonyOS SDK | 5.0.5(17)，API 17，SDK 5.0.5.165 |
| hvigor | 5.17.6 |
| 语言 / 框架 | ArkTS / ArkUI（Stage 模型） |
| 测试框架 | Hypium 1.0.21 + Hamock 1.0.0 |
| 运行载体 | DevEco 自带模拟器 Huawei_Phone（x86_64，1260 × 2720，API 17） |

## 目录结构

```
SpaceForge/
├── AppScope/                     应用级配置与图标
├── entry/src/main/ets/
│   ├── entryability/EntryAbility.ets
│   ├── model/       Types.ets（数据结构）、Catalog.ets（底图与物件目录）
│   ├── logic/       LayoutEngine.ets / SchemeService.ets / LayoutHistory.ets / Codec.ets
│   ├── store/       SchemeRepository.ets（RDB）、EditorStateStore.ets（Preferences）
│   ├── view/        PlatePainter.ets / ThumbView.ets / NameDialog.ets
│   └── pages/       Index.ets（方案库）、Editor.ets（编辑画布）
├── entry/src/test/                24 条纯逻辑用例
├── entry/src/ohosTest/            6 条 RDB 用例（设备执行）
├── docs/                          需求说明书、架构图、演示视频
└── screenshots/                   运行截图
```

## 运行方法

### 1. DevEco Studio 打开

`File → Open` 选择本目录，等待 Sync 完成后选 `entry` 模块，运行到模拟器或真机。

### 2. 命令行构建（本项目实际使用的方式）

```powershell
cd D:\ss\SpaceForge
.\build.ps1                 # 产出 entry\build\default\outputs\default\entry-default-unsigned.hap
.\build.ps1 -Target test    # 产出测试包 entry\build\default\outputs\ohosTest\entry-ohosTest-unsigned.hap
```

`build.ps1` 已固定设置 `DEVECO_SDK_HOME`、`JAVA_HOME`（jbr）与 node/ohpm PATH，并以 `--no-daemon` 调用 hvigor。

### 3. 安装与启动（模拟器）

```powershell
$hdc = "D:\school\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"
& $hdc list targets                                        # 应显示 127.0.0.1:5555
& $hdc install -r entry\build\default\outputs\default\entry-default-unsigned.hap
& $hdc shell aa start -a EntryAbility -b com.ss.spaceforge
& $hdc shell aa force-stop com.ss.spaceforge               # 验证冷启动恢复用
```

### 4. 跑自动化测试

```powershell
$hdc shell "aa test -b com.ss.spaceforge -m entry_test -s unittest OpenHarmonyTestRunner -s timeout 120000"
```

实测结果：`Tests run: 30, Failure: 0, Error: 0, Pass: 30`。

## 界面截图

| 方案库首页 | 新建方案 | 编辑画布 |
| --- | --- | --- |
| ![](screenshots/02_首页.jpeg) | ![](screenshots/03_新建弹窗.jpeg) | ![](screenshots/11_五个物件.jpeg) |

| 拖动产生重叠 | 旋转与越界 | 保存成功 |
| --- | --- | --- |
| ![](screenshots/12_拖动重叠.jpeg) | ![](screenshots/17_旋转越界.jpeg) | ![](screenshots/20_保存成功.jpeg) |

| 冷启动后恢复 | 三份方案 | 展位底图 |
| --- | --- | --- |
| ![](screenshots/21_重启后方案库.jpeg) | ![](screenshots/26_三份方案.jpeg) | ![](screenshots/24_返回方案库.jpeg) |

运行录屏：`docs/SpaceForge演示.mp4`（模拟器真实截帧合成，78 帧）。

## 文档

- `docs/软件需求说明书.docx`：选题、模块划分、数据模型、接口、分工、测试与验收方式
- `docs/架构图.png`：系统分层架构
