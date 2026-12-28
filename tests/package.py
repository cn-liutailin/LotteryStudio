"""Build clean distributable ZIPs from a staged Windows export and source."""
import argparse
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import re, json, tempfile, shutil, filecmp
from datetime import datetime

root = Path(__file__).resolve().parents[1]
args = argparse.ArgumentParser()
args.add_argument("export", type=Path)
args.add_argument("destination", type=Path)
opt = args.parse_args()
version = re.search(r'config/version="([^"]+)"', (root/"godot/project.godot").read_text("utf8"))[1]
opt.destination.mkdir(parents=True, exist_ok=True)
if json.loads((root/"web/config/events.json").read_text("utf-8-sig")) != {"v":1,"events":[]}:
    raise SystemExit("Distribution packages require an empty events template")

def files(*patterns):
    return {p.relative_to(root).as_posix():p for pattern in patterns for p in root.glob(pattern) if p.is_file()}

workspace = root.parent.parent
sync = (root == workspace/"Source"/"LotteryStudio" and
        opt.destination.resolve() == workspace/"packages")
staging = tempfile.TemporaryDirectory(dir=opt.destination, prefix=".publish-")
stage = Path(staging.name)
updates = {}

def package(kind, entries, prefix="LotteryStudio/"):
    target = stage/f"LotteryStudio-{version}-{kind}.zip"
    with ZipFile(target,"x",compression=ZIP_DEFLATED,compresslevel=6) as z:
        for name,path in sorted(entries.items()):
            if "data" in Path(name).parts or name.endswith((".bak",".tmp",".zip")):
                raise ValueError(name)
            z.write(path,prefix+name)
    with ZipFile(target) as z:
        if z.testzip() is not None or len(z.namelist())!=len(entries):
            raise IOError(target)
        updates[opt.destination/target.name] = target
        if sync:
            for name,source in entries.items():
                if z.read(prefix+name) != source.read_bytes():
                    raise IOError(f"Source changed during packaging: {source}")
                if kind=="Source":
                    continue  # The working tree is authoritative, never unpack over Git.
                folder = workspace/"Web" if kind=="Web" else workspace/"Windows"/"LotteryStudio"
                dest = folder/name
                if name in ("config/events.json","web/config/events.json") and dest.exists():
                    continue
                updates[dest] = source
        print(target.name,len(z.namelist()),target.stat().st_size)

web=files("web/*.js","web/*.html","web/*.css","web/config/events.json","web/vendor/*")
if "web/registration.js" not in web:
    raise SystemExit("Missing registration.js")
common=web|files("docs/*.md","docs/*.txt","camera/*.txt","camera/*.dll","camera/*.exe",
                 "tests/rehearsal.csv","IconPark-NOTICE.txt","README.md")
if not {"camera/LotteryCamera.exe","camera/zxing.dll"}.issubset(common):
    raise SystemExit("Missing camera dependencies")
package("Windows-x64",common|{name:opt.export/name for name in ["LotteryStudio.exe","LotteryStudio.pck"]})
package("Web",{k[4:]:v for k,v in web.items()},"")
package("Source",common|files("godot/core/*","godot/ui/*","godot/tests/*","godot/project.godot",
        "godot/export_presets.cfg","tests/*.cjs","tests/*.py","tests/CapsuleChamber.sf2","tests/vectors.json","camera/*.cs",
        "camera/*.ps1",".github/workflows/*.yml",".gitattributes",".gitignore"))


if sync:
    updates[workspace/"Windows"/"LotteryStudio"/"先读我.txt"] = root/"README.md"
    guide = stage/"README.md"
    guide.write_text((root/"README.md").read_text("utf8") + """
## 本机文件

- Source/LotteryStudio 为源码工作目录，保留 Git 历史。
- Windows/LotteryStudio 为现场工作台，可直接运行 LotteryStudio.exe。
- Web 为独立静态发布目录。首次部署请放入工作台导出的 config/events.json。
- packages 保存各版源码、Windows 和 Web 压缩包。重打包时旧文件保留在 history 下。
- 发布前关闭工作台。同步保留已有的两份网页活动配置和 Windows 活动数据。
""",encoding="utf8")
    updates[workspace/"README.md"] = guide

# Prepare every changed file before committing. Preserve originals for rollback.
base = workspace if sync else opt.destination.resolve()
history = opt.destination/"history"/datetime.now().strftime("%Y%m%d-%H%M%S-%f")
pending = []
for dest,src in updates.items():
    dest = dest.absolute()
    if not dest.resolve().is_relative_to(base) or dest.resolve()!=dest:
        raise ValueError(f"Unexpected release path: {dest}")
    if dest.exists() and filecmp.cmp(dest,src,shallow=False):
        continue
    rel = dest.relative_to(base)
    item = stage/"new"/rel
    item.parent.mkdir(parents=True,exist_ok=True)
    shutil.copy2(src,item)
    if not filecmp.cmp(item,src,shallow=False):
        raise IOError(item)
    backup = None
    if dest.exists():
        backup = history/rel
        backup.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(dest,backup)
    pending.append((item,dest,backup))
done = []
try:
    for item,dest,backup in pending:
        dest.parent.mkdir(parents=True,exist_ok=True)
        item.replace(dest)
        done.append((dest,backup))
    for dest,src in updates.items():
        if not filecmp.cmp(dest,src,shallow=False):
            raise IOError(dest)
except BaseException:
    for dest,backup in reversed(done):
        if backup:
            shutil.copy2(backup,dest)
        else:
            dest.unlink()
    raise
staging.cleanup()
print("Local folders synchronized" if sync else "Packages verified",len(done),"files changed")
