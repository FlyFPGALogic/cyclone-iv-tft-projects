"""Compare all unpacked pixels in the supplied VIDEO.BIN to the 30 fps master."""
import hashlib
import struct
import subprocess
from pathlib import Path
import numpy as np

root = Path(__file__).resolve().parents[1]
master = root / "demo/sm8628149.mp4"
binary = root / "sdcard/VIDEO.BIN"
ffmpeg = next((root / "tools/vendor/imageio_ffmpeg/binaries").glob("ffmpeg*.exe"))
assert hashlib.sha256(master.read_bytes()).hexdigest() == "faf50034a3f0a9bf5f4180e720ecf6aea6b21f0b64972b0104898662dec7442d"
cmd = [str(ffmpeg), "-v", "error", "-xerror", "-i", str(master), "-an",
       "-vf", "scale=360:270:flags=area,format=gray", "-f", "rawvideo", "pipe:1"]
unpack = ((np.arange(256)[:, None] >> np.arange(0, 8, 2)) & 3).astype(np.uint8)
levels = np.zeros(4, dtype=np.int64)
with binary.open("rb") as f, subprocess.Popen(cmd, stdout=subprocess.PIPE) as proc:
    header = f.read(512)
    assert struct.unpack("<4sHHH", header[:10]) == (b"TFT1", 6573, 360, 270)
    for i in range(6573):
        packet = f.read(24576)
        assert len(packet) == 24576 and packet[24300:] == bytes(276), i
        src = np.frombuffer(proc.stdout.read(97200), dtype=np.uint8)
        pixels = unpack[np.frombuffer(packet[:24300], dtype=np.uint8)].ravel()
        assert src.size == pixels.size == 97200, i
        assert np.array_equal(pixels, np.rint(src / 85.0)), i
        levels += np.bincount(pixels, minlength=4)
    assert not f.read(1) and not proc.stdout.read(1) and proc.wait() == 0
print("PASS 6573 frames. Pixel counts by level:", *levels)
with binary.open("rb") as f:
    print("VIDEO.BIN SHA256", hashlib.file_digest(f, "sha256").hexdigest())
