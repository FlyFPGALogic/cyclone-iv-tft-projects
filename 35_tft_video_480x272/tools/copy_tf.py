"""Copy only the supplied film to a user-selected FAT32 removable drive."""
import ctypes as ct
import hashlib
import os
from pathlib import Path
import shutil
import string

SOURCE = Path(__file__).resolve().parents[1] / "board" / "VIDEO.BIN"
EXPECTED = "9a1e158509d814755808dd692de4c38f6a9267bd62a4633f50c18f53acf37508"

def cards():
    kernel = ct.windll.kernel32
    found = {}
    mask = kernel.GetLogicalDrives()
    for i, letter in enumerate(string.ascii_uppercase):
        if not (mask & (1 << i)):
            continue
        drive = letter + ":\\"
        if kernel.GetDriveTypeW(drive) != 2:
            continue
        fs = ct.create_unicode_buffer(64)
        label = ct.create_unicode_buffer(261)
        if kernel.GetVolumeInformationW(drive, label, len(label), None, None, None, fs, len(fs)):
            found[letter] = (Path(drive), fs.value, label.value)
    return found

def verify(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024**2), b""):
            digest.update(chunk)
    if digest.hexdigest() != EXPECTED:
        raise ValueError(f"{path} 与原片数据不符，请检查文件。工具不会覆盖已有文件。")

def install(root, fs):
    if fs != "FAT32":
        raise ValueError("请使用 FAT32 卡。没有写入或格式化磁盘。")
    verify(SOURCE)
    dest = root / "VIDEO.BIN"
    if not dest.exists():
        if shutil.disk_usage(root).free < SOURCE.stat().st_size:
            raise ValueError("剩余空间不足，请预留至少 22 MB。")
        print(f"正在复制到 {dest}，请勿拔卡。")
        with SOURCE.open("rb") as src, dest.open("xb") as out:
            shutil.copyfileobj(src, out, 1024**2)
            out.flush()
            os.fsync(out.fileno())
    verify(dest)
    print(f"{dest} 校验通过。请安全弹出，在板子断电时插卡，再上电播放。")

def main():
    choices = cards()
    if not choices:
        raise ValueError("未检测到可移动磁盘。请接入读卡器，或手动把 board 下的 VIDEO.BIN 复制到 TF 卡根目录。")
    for drive, fs, label in choices.values():
        print(drive, label, fs, "%.1f GB" % (shutil.disk_usage(drive).total / 10**9))
    key = input("请输入 TF 卡盘符，如 E（回车取消） ").strip().upper().rstrip("\\:")
    if not key:
        return
    if key not in choices or choices[key] != cards().get(key):
        raise ValueError("未找到该可移动磁盘，请核对盘符。")
    root, fs, _ = choices[key]
    install(root, fs)

if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, EOFError) as exc:
        raise SystemExit(str(exc))

