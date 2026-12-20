"""把抓到的帧序列合成为 mp4 演示视频"""
import os
import sys

import imageio.v2 as imageio

FRAMES = r"D:\ss\SpaceForge\frames"
OUT = r"D:\ss\SpaceForge\docs\SpaceForge演示.mp4"
FPS = 1.6

files = sorted(f for f in os.listdir(FRAMES) if f.lower().endswith(".jpeg"))
if not files:
    print("no frames")
    sys.exit(1)

frames = []
for name in files:
    img = imageio.imread(os.path.join(FRAMES, name))
    frames.append(img)

h, w = frames[0].shape[:2]
# 统一缩到 630x1360，控制体积
target_w = 630
target_h = int(h * target_w / w)
resized = []
for img in frames:
    if img.shape[:2] != (target_h, target_w):
        pil = __import__("PIL.Image", fromlist=["Image"]).fromarray(img)
        img = __import__("numpy").array(pil.resize((target_w, target_h)))
    resized.append(img)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
writer = imageio.get_writer(OUT, fps=FPS, codec="libx264", quality=7, macro_block_size=1)
for img in resized:
    writer.append_data(img)
writer.close()
print("written", OUT, len(resized), "frames")
