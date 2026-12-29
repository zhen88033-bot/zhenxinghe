"""把已在 Godot 导入过的《元安末路》装入独立资源包。原工程只读。"""
import re
import sys
from pathlib import Path
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
source = Path(sys.argv[1] if len(sys.argv) > 1 else "C:/D盘迁移/元安末路").resolve()
target = root / "导出/元安末路.zip"
target.parent.mkdir(exist_ok=True)
config = (source / "project.godot").read_text(encoding="utf8")
config = re.sub(r"^McpInteractionServer=.*$", "", config, flags=re.M)
config = config.replace('[autoload]', '[autoload]\nPhoneDisplay="*res://phone_display.gd"')
config = config.replace('config/name="元安末路"', 'config/name="枕星河手机元安末路"')
config = config.replace('[display]', '''[display]
window/size/initial_position_type=0
window/size/initial_position=Vector2i(-24000, -24000)
window/size/borderless=true
window/size/no_focus=true''')
files = {"assets/generated_assets/game-icon.png", "LICENSE", ".godot/global_script_class_cache.cfg", ".godot/uid_cache.bin"}
for directory in ("scripts", "scene", "resource", "resource_files", "data", "fx", "assets"):
    for path in (source / directory).rglob("*"):
        if path.is_dir():
            continue
        if path.suffix == ".import":
            files.update(re.findall(r'^path(?:\.\w+)?="res://([^"]+)"', path.read_text(encoding="utf8"), re.M))
        elif path.suffix.lower() not in {".gd", ".tscn", ".tres", ".json", ".gdshader", ".txt", ".cfg", ".gdshaderinc", ".res"}:
            continue
        files.add(path.relative_to(source).as_posix())
temp = target.with_suffix(".tmp")
with ZipFile(temp, "w") as pack:
    pack.writestr("project.godot", config)

    for name in sorted(files):
        path = source / name
        if ".." in path.parts or not path.is_relative_to(source):
            raise ValueError(name)
        # Godot 4.8 的双向增长控件改尺寸后会偏移，最后定位。
        if name == "scripts/ui_scripts/main_menu_visual.gd":
            text = path.read_text(encoding="utf8")
            pos = "\tcontrolled_by_piece.position = frame_box.position"
            size = "\tcontrolled_by_piece.size = frame_box.size"
            pack.writestr(name, text.replace(pos + "\n" + size, size + "\n" + pos))
        else:
            pack.write(path, name)
    pack.write(root / "工具/元安末路投屏.gd", "phone_display.gd")
temp.replace(target)
print(target, target.stat().st_size)

