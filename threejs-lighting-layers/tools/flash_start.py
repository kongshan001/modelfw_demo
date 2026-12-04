#!/usr/bin/env python3
"""在录屏里找到品红闪屏标记的起始时间（秒），用于裁掉加载黑屏。

用法：python3 tools/flash_start.py <raw.webm>
输出：一个浮点数（秒）；找不到输出 -1。
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

raw = sys.argv[1]
tmp = tempfile.mkdtemp(prefix="flash-")
subprocess.run(
    ["ffmpeg", "-v", "error", "-i", raw, "-vf", "fps=10,scale=320:-1", os.path.join(tmp, "f_%04d.png")],
    check=True,
)
frames = sorted(f for f in os.listdir(tmp) if f.endswith(".png"))
for i, name in enumerate(frames):
    arr = np.asarray(Image.open(os.path.join(tmp, name)).convert("RGB"), dtype=np.int16)
    magenta = ((arr[:, :, 0] > 160) & (arr[:, :, 2] > 160) & (arr[:, :, 1] < 120)).mean()
    if magenta > 0.2:
        print(f"{i / 10.0:.2f}")
        sys.exit(0)
print("-1")
sys.exit(1)
