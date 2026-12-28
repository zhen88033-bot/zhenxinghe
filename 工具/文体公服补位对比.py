"""将真实 Godot 同机位实拍并排，不生成替代性图片。
用法：python 文体公服补位对比.py 实拍目录
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

folder = Path(sys.argv[1])
a = folder / "R1彩电大楼-改前.png"
b = folder / "R1彩电大楼-改后.png"
if not (a.is_file() and b.is_file()):
    raise SystemExit("需要真实的改前、改后两张实拍")
left, right = Image.open(a).convert("RGB"), Image.open(b).convert("RGB")
if left.size != right.size:
    raise SystemExit("两张实拍分辨率应完全相同")
fonts = [Path("C:/Windows/Fonts/msyh.ttc"),
         Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")]
font = next((ImageFont.truetype(str(x), 24) for x in fonts if x.is_file()), None)
if font is None:
    raise SystemExit("请安装支持中文的字体")
w, h = left.size
out = Image.new("RGB", (w * 2, h + 42), "#252832")
out.paste(left, (0, 42))
out.paste(right, (w, 42))
d = ImageDraw.Draw(out)
d.text((20, 7), "改前", fill="white", font=font)
d.text((w + 20, 7), "改后", fill="white", font=font)
out.save(folder / "R1彩电大楼-对比.png")
