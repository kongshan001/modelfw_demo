"""Compose contact sheet, 25% thumbnail, pure-black silhouette, and turntable
GIF/MP4 for 小铃 / Xiaoling (system Python + Pillow + ffmpeg).

  python3 scripts/make_sheets.py
  python3 scripts/make_turntable.py    # frames → GIF + MP4
"""

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(ROOT, 'renders')

BG = (246, 240, 232)
INK = (36, 34, 58)
MUTED = (104, 100, 122)
RED = (201, 55, 47)

VIEWS = [('front', 'FRONT  ·  正面'), ('three_quarter', '3/4  ·  四分之三'),
         ('side', 'SIDE  ·  侧面'), ('back', 'BACK  ·  背面')]

TITLE_H = 128
CELL_W, CELL_H = 720, 900
GAP = 0

font_cn = ImageFont.truetype('/System/Library/Fonts/PingFang.ttc', 46)
font_lbl = ImageFont.truetype('/System/Library/Fonts/PingFang.ttc', 26)
font_meta = ImageFont.truetype('/System/Library/Fonts/HelveticaNeue.ttc', 20)

sheet = Image.new('RGB', (CELL_W * 2, TITLE_H + CELL_H * 2), BG)
draw = ImageDraw.Draw(sheet)
draw.text((46, 24), 'XIAOLING · 小铃', font=font_cn, fill=INK)
draw.text((48, 84),
          'Original wa-fu imouto  ·  5.4 heads  ·  indigo hair / teal eyes  ·  '
          'Blender 3.4.1 EEVEE Legacy  ·  toon + inverted-hull outline',
          font=font_meta, fill=MUTED)
draw.line((46, TITLE_H - 12, sheet.width - 46, TITLE_H - 12), fill=RED, width=3)

for i, (name, label) in enumerate(VIEWS):
    img = Image.open(os.path.join(R, name + '.png')).convert('RGB')
    img = img.resize((CELL_W, CELL_H), Image.LANCZOS)
    x = (i % 2) * CELL_W
    y = TITLE_H + (i // 2) * CELL_H
    sheet.paste(img, (x, y))
    box = draw.textbbox((0, 0), label, font=font_lbl)
    tw = box[2] - box[0]
    draw.rounded_rectangle((x + 22, y + 22, x + 44 + tw, y + 60), radius=8,
                           fill=(252, 248, 240))
    draw.text((x + 32, y + 28), label, font=font_lbl, fill=INK)
    if i % 2 == 0:
        draw.line((x + CELL_W - 1, y, x + CELL_W - 1, y + CELL_H),
                  fill=(226, 216, 204), width=2)
    if i // 2 == 0:
        draw.line((x, y + CELL_H - 1, x + CELL_W, y + CELL_H - 1),
                  fill=(226, 216, 204), width=2)

sheet.save(os.path.join(R, 'contact_sheet.png'), optimize=True)
thumb = sheet.resize((sheet.width // 4, sheet.height // 4), Image.LANCZOS)
thumb.save(os.path.join(R, 'contact_sheet_25pct.png'), optimize=True)

# pure-black silhouette check from the transparent alpha plate
raw = Image.open(os.path.join(R, '_silhouette_raw.png')).convert('RGBA')
alpha = raw.getchannel('A').point(lambda a: 255 if a > 127 else 0)
sil = Image.new('RGB', raw.size, (255, 255, 255))
sil.paste((0, 0, 0), (0, 0), alpha)
sil.save(os.path.join(R, 'silhouette_front.png'), optimize=True)
black = sum(1 for p in alpha.getdata() if p)
print('SHEETS_OK contact=%s thumb=%s silhouette=%s black_px=%.2f%%' % (
    os.path.join(R, 'contact_sheet.png'),
    os.path.join(R, 'contact_sheet_25pct.png'),
    os.path.join(R, 'silhouette_front.png'),
    100.0 * black / (alpha.width * alpha.height)))
