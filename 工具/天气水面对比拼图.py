"""将实际 Godot 截图左右并排，缺任何原图即退出；不会生成或模拟游戏画面。
python 工具/天气水面对比拼图.py 改前目录 改后目录 输出目录
"""
from argparse import ArgumentParser
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

STATES = ("晴天", "雷雨", "雨后", "晴雪", "晚霞", "梦境")


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    font_path = Path(__file__).resolve().parents[1] / "资源" / "庆科黄油体.ttf"
    font = ImageFont.truetype(str(font_path), 27)
    pairs = []
    for state in STATES:
        a, b = (directory / (state + ".png") for directory in (args.before, args.after))
        try:
            with Image.open(a) as left, Image.open(b) as right:
                if left.size != right.size or left.format != "PNG" or right.format != "PNG":
                    parser.error(f"{state} 的两份原图必须为同尺寸 PNG")
                if left.size != (1280, 720):
                    parser.error(f"{state} 的原图不是固定 1280×720 画幅")
                pairs.append((state, a, b))
        except OSError as exc:
            parser.error(f"{state} 缺少游戏原图: {exc}")
    args.output.mkdir(parents=True, exist_ok=True)
    for state, a, b in pairs:
        with Image.open(a) as left, Image.open(b) as right:
            width, height = left.size
            canvas = Image.new("RGB", (width * 2 + 12, height + 48), "#15202a")
            draw = ImageDraw.Draw(canvas)
            draw.text((18, 8), "改前 · " + state, fill="#ffffff", font=font)
            draw.text((width + 30, 8), "改后 · " + state, fill="#ffffff", font=font)
            canvas.paste(left.convert("RGB"), (0, 48))
            canvas.paste(right.convert("RGB"), (width + 12, 48))
            canvas.save(args.output / (state + "-实拍对比.png"))


if __name__ == "__main__":
    main()
