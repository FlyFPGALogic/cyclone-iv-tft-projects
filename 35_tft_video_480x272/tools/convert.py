"""Pack a local video as TFT1. Requires Python 3, NumPy and FFmpeg."""
from pathlib import Path
import argparse
import shutil
import struct
import subprocess
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
W, H = 360, 270
STRIDE = 48 * 512

def convert(source, output):
    bundled = ROOT / "tools/vendor/imageio_ffmpeg/binaries"
    ffmpeg = next(bundled.glob("ffmpeg*.exe"), None) or shutil.which("ffmpeg")
    if not ffmpeg:
        raise SystemExit("FFmpeg not found. Add ffmpeg to PATH.")
    if not source.is_file() or source.resolve() == output.resolve():
        raise SystemExit("Choose an existing video as input and a different output.")
    output.parent.mkdir(parents=True, exist_ok=True)
    tmp = output.with_suffix(".part")
    if tmp.resolve() == source.resolve():
        raise SystemExit("Input and temporary file must differ.")
    filters = ("fps=30,scale=360:270:flags=area:force_original_aspect_ratio=decrease,"
               "pad=360:270:(ow-iw)/2:(oh-ih)/2:black,format=gray")
    cmd = [str(ffmpeg), "-v", "error", "-xerror", "-nostdin", "-i", str(source),
           "-map", "0:v:0", "-an", "-vf", filters, "-f", "rawvideo", "pipe:1"]
    # Nearest of four luminance levels. Four consecutive pixels, first in bits 1:0.
    lut = ((np.arange(256) + 42) // 85).astype(np.uint8)
    frames = 0
    with tmp.open("wb") as f, subprocess.Popen(cmd, stdout=subprocess.PIPE) as proc:
        f.write(bytes(512))
        while True:
            block = proc.stdout.read(W * H)
            if not block:
                break
            if len(block) != W * H or frames == 65535:
                proc.kill()
                raise ValueError("Partial frame or input too long (max 65535 frames)")
            q = lut[np.frombuffer(block, dtype=np.uint8)]
            packed = q[::4] | (q[1::4] << 2) | (q[2::4] << 4) | (q[3::4] << 6)
            f.write(packed.tobytes())
            f.write(bytes(STRIDE - len(packed)))
            frames += 1
        if proc.wait() or not frames:
            raise RuntimeError("Video decoding failed")
        f.seek(0)
        f.write(struct.pack("<4sHHH", b"TFT1", frames, W, H))
    tmp.replace(output)
    print(f"{output} | {frames} frames | {output.stat().st_size} bytes")

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("source", type=Path, nargs="?", default=ROOT / "demo/sm8628149.mp4")
    p.add_argument("-o", "--output", type=Path, default=ROOT / "sdcard/VIDEO.BIN")
    args = p.parse_args()
    convert(args.source, args.output)
