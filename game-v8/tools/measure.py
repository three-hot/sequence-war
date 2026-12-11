"""按 GD23 视觉氛围规格验收清单量一张游戏截图。

用法：
  python measure.py evidence/shot2-t23.png [更多图片...]

输出每张图的：
  A2 平均亮度（规格 70.9 ±12）
  A3 暗部(<60) / 中间调 / 高光(>140) 占比（规格 ≥35% / ≥45% / ≤8%）
  暖色相占比（规格 22.5-45 度区间为主力，实测对标 58.4%）
  青绿紫占比（规格 <8%）
  近黑(<12) 占比（对标 30.5%）

只做统计，不改任何图片。
"""
import sys
import colorsys
from PIL import Image

WARM_LO, WARM_HI = 22.5, 45.0


def measure(path):
    im = Image.open(path).convert("RGB")
    # 只统计战斗画布区，跳过顶部 HUD（约 78px）与底部技能栏（约 90px），
    # 判定口径与规格 A2/A3 的「canvas 区域」一致。
    w, h = im.size
    box = (0, 78, w, h - 92)
    im = im.crop(box)
    px = list(im.getdata())
    n = len(px)

    total = 0
    dark = mid = high = 0
    near_black = 0
    warm = red = blue = cyan_green_purple = 0

    for r, g, b in px:
        lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
        total += lum
        if lum < 60:
            dark += 1
        elif lum <= 140:
            mid += 1
        else:
            high += 1
        if lum < 12:
            near_black += 1
        if max(r, g, b) - min(r, g, b) > 10:  # 近中性灰不参与色相统计
            hh, ll, ss = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            deg = hh * 360.0
            if WARM_LO <= deg <= WARM_HI:
                warm += 1
            elif deg < WARM_LO:
                red += 1
            elif 202.5 <= deg <= 225:
                blue += 1
            elif 60 <= deg < 202.5 or 225 < deg <= 330:
                cyan_green_purple += 1

    print(f"== {path}")
    print(f"   平均亮度        {total / n:6.1f} / 255   (规格 70.9 ±12)")
    print(f"   暗部 <60        {dark / n * 100:6.1f} %      (规格 ≥35%)")
    print(f"   中间调 60-140   {mid / n * 100:6.1f} %      (规格 ≥45%)")
    print(f"   高光 >140       {high / n * 100:6.1f} %      (规格 ≤8%)")
    print(f"   近黑 <12        {near_black / n * 100:6.1f} %      (对标 30.5%)")
    print(f"   暖 22.5-45°     {warm / n * 100:6.1f} %      (对标 58.4%)")
    print(f"   红 0-22.5°      {red / n * 100:6.1f} %      (对标 18.0%)")
    print(f"   蓝 202.5-225°   {blue / n * 100:6.1f} %      (对标 10.9%)")
    print(f"   青绿紫          {cyan_green_purple / n * 100:6.1f} %      (规格 <8%)")
    print()


if __name__ == "__main__":
    for p in sys.argv[1:]:
        measure(p)
