"""只将实际 Godot PNG 原图左右并排；不渲染、模拟或替代游戏画面。

运行: python 工具/楼宇实拍拼图.py 改前目录 改后目录 对比图目录
需要 Pillow；改前及改后必须有同名、同尺寸且齐全的八张原图；第三轮可加每个岗位的核验与归档原图。
"""
from pathlib import Path
import argparse
from PIL import Image, ImageDraw, ImageFont

ROLES = ("程序员", "通信维护员", "机房技术员", "审计助理", "律所助理",
         "招聘助理", "会展设计助理", "测绘助理")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    font = ImageFont.truetype(str(Path(__file__).resolve().parents[1] / "资源" / "庆科黄油体.ttf"), 27)
    # 第三轮有三个机位，缺图直接失败。兼容旧版本只有总览。
    groups = [""]
    for suffix in ("-核验", "-归档"):
        if any((d / (role + suffix + ".png")).exists() for d in (args.before, args.after) for role in ROLES):
            groups.append(suffix)
    roles = [role + suffix for suffix in groups for role in ROLES]
    # 先验证全部原图，缺图直接失败，不填占位图。
    for role in roles:
        left, right = (d / (role + ".png") for d in (args.before, args.after))
        with Image.open(left) as a, Image.open(right) as b:
            if a.size != b.size or a.format != "PNG" or b.format != "PNG":
                parser.error(f"{role} 的改前/改后原图必须是同画幅 PNG")
    args.output.mkdir(parents=True, exist_ok=True)
    for role in roles:
        with Image.open(args.before / (role + ".png")) as a, Image.open(args.after / (role + ".png")) as b:
            width, height = a.size
            canvas = Image.new("RGB", (width * 2 + 12, height + 46), "#15202a")
            draw = ImageDraw.Draw(canvas)
            draw.text((18, 7), f"改前｜{role}", fill="#eaf0f3", font=font)
            draw.text((width + 30, 7), f"改后｜{role}", fill="#eaf0f3", font=font)
            canvas.paste(a.convert("RGB"), (0, 46))
            canvas.paste(b.convert("RGB"), (width + 12, 46))
            canvas.save(args.output / (role + "-实拍对比.png"))

if __name__ == "__main__":
    main()
