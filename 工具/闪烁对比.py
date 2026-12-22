"""读 闪烁测试.gd 连拍的图，算每个像素忽明忽暗的程度（二阶差分，匀速移动的部分抵消掉）。
用法：python 工具/闪烁对比.py 改前 [改后]    热力图存在同一个文件夹里"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

base = Path(__file__).parent.parent / ".godot" / "闪烁测试"
for tag in sys.argv[1:]:
    folder = base / tag
    for first in sorted(folder.glob("*0.png")):
        title = first.stem[:-1]
        shots = [np.asarray(Image.open(folder / f"{title}{i}.png").convert("L"), np.float32) for i in range(9)]
        d = np.mean([np.abs(shots[i - 1] - 2 * shots[i] + shots[i + 1]) for i in range(1, 8)], axis=0)
        print(f"{tag} {title}: 平均 {d.mean():.2f}  闪得明显的像素 {100 * (d > 24).mean():.2f}%")
        Image.fromarray(np.clip(d * 4, 0, 255).astype(np.uint8)).save(folder / f"{title}热力.png")
