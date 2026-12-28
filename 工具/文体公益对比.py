"""合并实际 Godot 前后原图：python 工具/文体公益对比.py <实拍目录>。
需要 Pillow；不生成或伪造缺少的游戏截图。
"""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

folder = Path(sys.argv[1])
font_candidates = [Path("C:/Windows/Fonts/msyh.ttc"), Path("C:/Windows/Fonts/simhei.ttf"),
                   Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")]
font_path = next((p for p in font_candidates if p.exists()), None)
if font_path is None:
    raise SystemExit("没有中文字体，请安装微软雅黑或 Noto Sans CJK。")
font = ImageFont.truetype(str(font_path), 28)
for old in sorted(folder.glob("前_*.png")):
    name = old.name.removeprefix("前_")
    new = folder / ("后_" + name)
    if not new.is_file():
        print(f"缺少后图：{name}")
        continue
    with Image.open(old) as a, Image.open(new) as b:
        if a.size != b.size:
            print(f"尺寸不一致：{name}")
            continue
        w, h = a.size
        result = Image.new("RGB", (2 * w + 8, h + 48), "#24282b")
        result.paste(a.convert("RGB"), (0, 48))
        result.paste(b.convert("RGB"), (w + 8, 48))
        draw = ImageDraw.Draw(result)
        draw.text((16, 7), "改前", font=font, fill="#f5f3ed")
        draw.text((w + 24, 7), "改后", font=font, fill="#f5f3ed")
        result.save(folder / ("对比_" + name))
