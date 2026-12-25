"""画街车号牌用的字模：资源/贴图/车牌字.png，8 列 5 行，0-9、A-Z（去掉 I、O 的位置留空）、最后是省份简称「朔」。
用法：python 工具/车牌字.py（要 Pillow）。号牌都是虚构的，字用项目自带的字体。"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
root = Path(__file__).resolve().parent.parent
W, H = 64, 96
marks = "0123456789ABCDEFGHJKLMNPQRSTUVWXYZ朔"
sheet = Image.new("L", (W * 8, H * 5), 0)
font = ImageFont.truetype(str(root / "资源/庆科黄油体.ttf"), 256)
for i, ch in enumerate(marks):
    big = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(big).text((100, 60), ch, 255, font)
    glyph = big.crop(big.getbbox())
    # 号牌上的字又窄又高，一律撑到同样大小；1 留窄一点
    w = 24 if ch == "1" else (54 if ch == "朔" else 46)
    glyph = glyph.resize((w, 80), Image.LANCZOS)
    sheet.paste(glyph, (i % 8 * W + (W - w) // 2, i // 8 * H + 8))
sheet.save(root / "资源/贴图/车牌字.png", optimize=True)
print(len(marks), sheet.size)
