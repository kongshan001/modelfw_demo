"""Instance + subset OFL Noto fonts used by art and Godot preview.

Source: google/fonts (OFL 1.1). Output: assets/fonts/*.otf (~subset).
Run: python3 tools/art_gen/build_fonts.py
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

# All copy used by art_preview.gd / art boards. Keep this list in sync when
# UI text changes; regenerate the subset.
GLYPHS = set(
    ' !"#$%&\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~²·×–—‘’“”…≤▲▶▼◀◆◇★☆✓、。〈〉《》「」『』【】一七万三上下不与个中主久九二五交人仙件位体作佳使例信修倍倒值停傀像元全八六共关具再冲冷冻准击分列创初利制刻前剑剪力动助化区十千单卡印却厚原参友双取只召可同名后含员呼命唤噬四回囱图圆地场坠型基境墨壁壳复失头套始字存守宗定宫宽寸对小就尺尽尾局层屏山岑工布帧序底度廓引张影御循心成我战截所手托执技护报拾按排接描摆摇操收攻效敌数斗断方无时明星春显景晰暂最有未术朱材杖条来板果标核框桑桶检棋次每比气永池沈治波活流清满演火灭灯灰灵灼炉炭点炼烟烧烬焚熄熔爆版牌特独率玩环珀琥生用由甲界略疗百盘目直盾短砂砚破示秋种秒程窄立竖章符第管篓素紫级纯纸纹组结绘绪缩美考耗肩背胜能脉脚腹腿自色苏药荷薄蚀蛛蜥血行袖裂装览角警计许设评试读调象败赤足身轮辅边过近返远适通速道部配醒重钮锚长门间队防阵限集靠面顶预马驱验高髻魇黑！（），：；？'
)
# T-20261128-003 runtime UI supplement: new vertical-slice copy (data/*.json,
# battle scripts and acceptance tools) not present in the T-002 art subset.
GLYPHS |= set('§±伤低候兵内减及各合吐启嘲多寂将展已开当快愈戏把放散文新施杂案止步法消游焰留碎给被讽转逼闭除领首黯')

GLYPH_STR = "".join(sorted(GLYPHS))


def build(src: str, out_name: str, weight: int, family_hint: str):
    f = TTFont(os.path.join(TMP, src))
    if "fvar" in f:
        f = instantiateVariableFont(f, {"wght": weight}, updateFontNames=True)
    tmp = os.path.join(TMP, out_name.replace(".otf", "-full.otf"))
    f.save(tmp)
    out = os.path.join(OUT, out_name)
    cmd = [sys.executable, "-m", "fontTools.subset", tmp,
           f"--text={GLYPH_STR}", "--layout-features=*",
           "--name-IDs=*", "--name-legacy", "--name-languages=*",
           "--glyph-names", "--symbol-cmap", "--legacy-cmap",
           f"--output-file={out}"]
    subprocess.run(cmd, check=True)
    size = os.path.getsize(out)
    print(f"{out_name}: {size/1024:.0f} KB  glyphs={len(GLYPH_STR)}  ({family_hint} {weight})")


def main():
    os.makedirs(OUT, exist_ok=True)
    build("NotoSansSC.ttf", "NotoSansSC-Regular.otf", 400, "Noto Sans SC")
    build("NotoSansSC.ttf", "NotoSansSC-Bold.otf", 700, "Noto Sans SC")
    build("NotoSerifSC.ttf", "NotoSerifSC-Bold.otf", 700, "Noto Serif SC")
    build("NotoSerifSC.ttf", "NotoSerifSC-Black.otf", 900, "Noto Serif SC")
    for src, dst in (("OFL-Serif.txt", "OFL-NotoSerifSC.txt"),
                     ("OFL-Sans.txt", "OFL-NotoSansSC.txt")):
        with open(os.path.join(TMP, src), "rb") as fh:
            data = fh.read()
        with open(os.path.join(OUT, dst), "wb") as fh:
            fh.write(data)
    print("FONTS_OK")


if __name__ == "__main__":
    main()
