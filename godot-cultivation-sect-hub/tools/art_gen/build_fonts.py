"""Instance + subset OFL Noto fonts for the Hub project.

Source: google/fonts (OFL 1.1), cached at /tmp by the shared art pipeline.
Glyph set is derived from every text/source file in this project, so UI copy
added to scenes/scripts/docs is always covered. Run before build_assets.py:
    python3 tools/art_gen/build_fonts.py
"""
from __future__ import annotations

import os
import subprocess
import sys

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "fonts")
TMP = "/tmp"
SRC_SANS = os.path.join(TMP, "NotoSansSC.ttf")
SRC_SERIF = os.path.join(TMP, "NotoSerifSC.ttf")

BASE = set(" !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ"
           "[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~²·×–—‘’“”…≤≥▲▶▼◀◆◇★☆✓、。〈〉《》「」『』【】（）")
SKIP_DIRS = {"assets", "docs", ".godot", "__pycache__"}


def collect_glyphs() -> str:
    glyphs = set(BASE)
    exts = {".py", ".gd", ".tscn", ".md", ".json", ".txt", ".cfg", ".godot"}
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for fn in filenames:
            if os.path.splitext(fn)[1] not in exts:
                continue
            path = os.path.join(dirpath, fn)
            try:
                with open(path, encoding="utf-8") as fh:
                    txt = fh.read()
            except (UnicodeDecodeError, OSError):
                continue
            for ch in txt:
                if "一" <= ch <= "鿿" or ch in BASE:
                    glyphs.add(ch)
    return "".join(sorted(glyphs))


def build(src: str, out_name: str, weight: int, glyphs: str):
    f = TTFont(src)
    if "fvar" in f:
        f = instantiateVariableFont(f, {"wght": weight}, updateFontNames=True)
    tmp = os.path.join(TMP, out_name.replace(".otf", "-hub-full.otf"))
    f.save(tmp)
    out = os.path.join(OUT, out_name)
    cmd = [sys.executable, "-m", "fontTools.subset", tmp,
           f"--text={glyphs}", "--layout-features=*",
           "--name-IDs=*", "--name-legacy", "--name-languages=*",
           "--glyph-names", "--symbol-cmap", "--legacy-cmap",
           f"--output-file={out}"]
    subprocess.run(cmd, check=True)
    size = os.path.getsize(out)
    print(f"{out_name}: {size/1024:.0f} KB  glyphs={len(glyphs)}  wght={weight}")


def main():
    if not (os.path.exists(SRC_SANS) and os.path.exists(SRC_SERIF)):
        sys.exit("missing Noto source fonts in /tmp (NotoSansSC.ttf / NotoSerifSC.ttf)")
    os.makedirs(OUT, exist_ok=True)
    glyphs = collect_glyphs()
    print(f"glyph set: {len(glyphs)} chars")
    build(SRC_SANS, "NotoSansSC-Regular.otf", 400, glyphs)
    build(SRC_SANS, "NotoSansSC-Bold.otf", 700, glyphs)
    build(SRC_SERIF, "NotoSerifSC-Bold.otf", 700, glyphs)
    build(SRC_SERIF, "NotoSerifSC-Black.otf", 900, glyphs)
    for src, dst in (("OFL-Sans.txt", "OFL-NotoSansSC.txt"),
                     ("OFL-Serif.txt", "OFL-NotoSerifSC.txt")):
        with open(os.path.join(TMP, src), "rb") as fh:
            data = fh.read()
        with open(os.path.join(OUT, dst), "wb") as fh:
            fh.write(data)
    print("FONTS_OK")


if __name__ == "__main__":
    main()
