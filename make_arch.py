"""生成系统架构图（PNG），用于需求说明书与期末报告"""
import os

from PIL import Image, ImageDraw, ImageFont

W, H = 1500, 1080
BG = "#FFFFFF"
INK = "#2B2521"
MUTED = "#6B6259"
ACCENT = "#C9975B"

FONT = r"C:\Windows\Fonts\msyh.ttc"
FONT_B = r"C:\Windows\Fonts\msyhbd.ttc"


def font(size, bold=False):
    path = FONT_B if bold and os.path.exists(FONT_B) else FONT
    return ImageFont.truetype(path, size)


img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)

d.text((40, 32), "空间造物局 App 系统架构", font=font(34, True), fill=INK)
d.text((40, 84), "HarmonyOS 5.0.5 (API 17) · ArkTS / ArkUI · 独立完成，本人负责全部模块",
       font=font(19), fill=MUTED)


def box(x1, y1, x2, y2, title, lines, fill, border, title_size=22, line_size=17):
    d.rounded_rectangle([x1, y1, x2, y2], radius=14, fill=fill, outline=border, width=2)
    d.text((x1 + 18, y1 + 14), title, font=font(title_size, True), fill=INK)
    yy = y1 + 14 + title_size + 14
    for line in lines:
        d.text((x1 + 18, yy), line, font=font(line_size), fill=MUTED)
        yy += line_size + 10


def arrow(x1, y1, x2, y2, label=""):
    d.line([x1, y1, x2, y2], fill="#B9A88F", width=3)
    # 箭头
    if abs(y2 - y1) > abs(x2 - x1):
        dy = 9 if y2 > y1 else -9
        d.polygon([(x2, y2), (x2 - 7, y2 - dy), (x2 + 7, y2 - dy)], fill="#B9A88F")
    else:
        dx = 9 if x2 > x1 else -9
        d.polygon([(x2, y2), (x2 - dx, y2 - 7), (x2 - dx, y2 + 7)], fill="#B9A88F")
    if label:
        d.text(((x1 + x2) / 2 - 30, (y1 + y2) / 2 - 26), label, font=font(15), fill=MUTED)


# 表示层
box(40, 150, 720, 330, "表示层 pages", [
    "Index.ets  方案库首页：底图入口 / 方案列表 / 重命名 / 删除 / 草稿入口",
    "Editor.ets 编辑画布：物件增删改、手势拖动缩放、撤销重做、保存",
], "#FAF7F1", "#E3D6C2")

# 复用视图
box(760, 150, 1460, 330, "复用视图层 view", [
    "PlatePainter.ets  Canvas 绘制底图 / 物件 / 缩略图",
    "ThumbView.ets     方案列表缩略图组件",
    "NameDialog.ets    新建与重命名共用的输入弹窗",
], "#FAF7F1", "#E3D6C2")

# 业务逻辑
box(40, 400, 940, 650, "业务逻辑层 logic（纯函数 + 可单测）", [
    "LayoutEngine.ets   旋转规范化、包围盒、边界夹紧、重叠率与冲突检测、缩放旋转约束",
    "SchemeService.ets  方案建模、名称校验、物件新增与自动找位、40 件上限、摘要统计",
    "LayoutHistory.ets  快照式撤销 / 重做栈，容量裁剪与新操作截断重做分支",
    "Codec.ets          物件数组 <-> JSON 序列化，损坏数据的容错解码",
], "#F3F7F1", "#C9DCC5")

# 数据层
box(980, 400, 1460, 650, "数据持久化层 store", [
    "SchemeRepository.ets",
    "  RDB：space_forge.db（表 schemes）",
    "  增删改查 / 重命名 / 计数",
    "",
    "EditorStateStore.ets",
    "  Preferences：草稿 + 最近方案 id",
], "#F1F4F9", "#C3D2E6")

# 模型
box(40, 720, 940, 900, "数据模型 model", [
    "Types.ets    SpaceItem（x/y/w/h/rot/z）、SchemeData、BasePlate、LayoutReport、ConflictPair、Bounds",
    "Catalog.ets  3 种底图 + 8 种物件定义，颜色 / 默认尺寸 / 网格",
], "#FBF3E6", "#E8CFA6")

# 测试
box(980, 720, 1460, 900, "测试", [
    "src/test  + src/ohosTest",
    "30 条自动化用例（正常 / 边界 / 异常）",
    "设备实测：Tests run 30, Pass 30",
], "#F7F1F6", "#DCC9DA")

# 依赖箭头
arrow(720, 240, 754, 240, "使用")
arrow(380, 330, 380, 396, "调用")
arrow(944, 525, 976, 525, "读写")
arrow(500, 652, 500, 714, "依赖")
d.text((300, 106), "页面 → 视图 → 逻辑 → 存储 的单向依赖，核心规则集中在 logic 层便于单测",
       font=font(17), fill=ACCENT)

out = r"D:\ss\SpaceForge\docs\架构图.png"
os.makedirs(os.path.dirname(out), exist_ok=True)
img.save(out)
print("saved", out)
