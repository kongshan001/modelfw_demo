"""《拾烬行》原创程序化美术 · 共用色板与绘制工具.

All art in this project is generated from primitives (Pillow) in this
repository. No reference-game sprites, UI crops or traced art are used.
Palette: ink-black basalt + ember amber + spirit mint + vermilion seal.
"""
from __future__ import annotations

import math
import os

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

# ---------------------------------------------------------------------------
# palette
# ---------------------------------------------------------------------------
INK = (10, 12, 15, 255)          # strongest outline / darkest ink
INK_2 = (18, 22, 26, 255)
INK_SOFT = (27, 33, 37, 255)
BASALT = (34, 39, 43, 255)
BASALT_2 = (46, 52, 56, 255)
SLATE = (74, 82, 83, 255)
ASH = (140, 133, 120, 255)
PAPER = (233, 223, 200, 255)     # warm paper cream
PAPER_HI = (248, 241, 224, 255)
PAPER_LO = (196, 183, 158, 255)

AMBER = (242, 163, 60, 255)
AMBER_HI = (255, 201, 112, 255)
AMBER_LO = (179, 84, 31, 255)
EMBER = (255, 122, 52, 255)
EMBER_DEEP = (142, 42, 27, 255)

MINT = (127, 230, 195, 255)
MINT_HI = (206, 255, 238, 255)
MINT_LO = (56, 156, 128, 255)
JADE = (74, 142, 116, 255)

VERMILION = (208, 67, 43, 255)
VERMILION_HI = (242, 112, 82, 255)
VERMILION_DEEP = (137, 38, 26, 255)

INK_TEAL = (45, 74, 80, 255)
INK_TEAL_HI = (74, 108, 111, 255)
INK_TEAL_LO = (27, 45, 50, 255)
HAIR_INK = (24, 39, 43, 255)
MOSS = (110, 139, 90, 255)
MOSS_HI = (160, 184, 132, 255)
MOSS_LO = (74, 98, 61, 255)
COPPER = (122, 74, 52, 255)
GOLD = (214, 169, 90, 255)
GOLD_HI = (245, 213, 150, 255)

GRAY_PURPLE = (91, 83, 100, 255)
GRAY_PURPLE_HI = (128, 119, 137, 255)
GRAY_PURPLE_LO = (55, 49, 61, 255)
CHARCOAL = (32, 31, 34, 255)
BONE = (203, 190, 162, 255)

WHITE = (255, 255, 255, 255)
BLACK = (0, 0, 0, 255)


def rgba(c, a):
    return (c[0], c[1], c[2], max(0, min(255, int(a))))


def mix(c1, c2, t):
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
        255,
    )


# ---------------------------------------------------------------------------
# font lookup (OFL Noto; system fallback for local dev only)
# ---------------------------------------------------------------------------
FONT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(
    os.path.abspath(__file__)))), "assets", "fonts")
SERIF = os.path.join(FONT_DIR, "NotoSerifSC-Bold.otf")
SERIF_BLACK = os.path.join(FONT_DIR, "NotoSerifSC-Black.otf")
SANS = os.path.join(FONT_DIR, "NotoSansSC-Regular.otf")
SANS_BOLD = os.path.join(FONT_DIR, "NotoSansSC-Bold.otf")


def font(path, size):
    from PIL import ImageFont
    if os.path.exists(path):
        return ImageFont.truetype(path, size)
    for fb in ("/System/Library/Fonts/Supplemental/Songti.ttc",
               "/System/Library/Fonts/PingFang.ttc"):
        if os.path.exists(fb):
            return ImageFont.truetype(fb, size)
    return ImageFont.load_default()


# ---------------------------------------------------------------------------
# canvases / primitives
# ---------------------------------------------------------------------------
class Fig:
    """Supersampled RGBA canvas with design-space primitives."""

    def __init__(self, w: int, h: int, s: int = 4):
        self.W, self.H, self.S = w, h, s
        self.img = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def _pt(self, p):
        return (p[0] * self.S, p[1] * self.S)

    def _pts(self, pts):
        return [(x * self.S, y * self.S) for x, y in pts]

    def _soft_draw(self, bbox, fn, fill):
        """Alpha-blend soft fills; PIL's ImageDraw otherwise overwrites alpha."""
        if fill is not None and fill[3] < 255:
            x0, y0, x1, y1 = [int(v) - 2 for v in bbox]
            x1 = int(bbox[2]) + 3
            y1 = int(bbox[3]) + 3
            x0 = max(0, x0); y0 = max(0, y0)
            x1 = min(self.img.size[0], x1); y1 = min(self.img.size[1], y1)
            if x1 <= x0 or y1 <= y0:
                return
            layer = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
            fn(ImageDraw.Draw(layer), -x0, -y0)
            self.img.alpha_composite(layer, (x0, y0))
        else:
            fn(self.d, 0, 0)

    def ellipse(self, cx, cy, rx, ry, fill=None, outline=None, width=1.0):
        box = [(cx - rx) * self.S, (cy - ry) * self.S,
               (cx + rx) * self.S, (cy + ry) * self.S]
        if fill is not None and fill[3] < 255:
            def f(d, ox, oy):
                d.ellipse([box[0] + ox, box[1] + oy, box[2] + ox, box[3] + oy],
                          fill=fill, outline=outline,
                          width=max(1, int(width * self.S)))
            self._soft_draw(box, f, fill)
        else:
            self.d.ellipse(box, fill=fill, outline=outline,
                           width=max(1, int(width * self.S)))

    def circle(self, cx, cy, r, fill=None, outline=None, width=1.0):
        self.ellipse(cx, cy, r, r, fill, outline, width)

    def poly(self, pts, fill=None, outline=None, width=1.0, joint="curve"):
        pp = self._pts(pts)
        if fill is not None and fill[3] < 255:
            xs = [p[0] for p in pp]; ys = [p[1] for p in pp]
            box = (min(xs), min(ys), max(xs), max(ys))
            def f(d, ox, oy):
                q = [(x + ox, y + oy) for x, y in pp]
                d.polygon(q, fill=fill)
                if outline is not None and width > 0:
                    d.line(q + [q[0]], fill=outline,
                           width=max(1, int(width * self.S)), joint=joint)
            self._soft_draw(box, f, fill)
            return
        if fill is not None:
            self.d.polygon(pp, fill=fill)
        if outline is not None and width > 0:
            self.d.line(pp + [pp[0]], fill=outline,
                        width=max(1, int(width * self.S)), joint=joint)

    def line(self, pts, fill, width=1.0, joint="curve"):
        self.d.line(self._pts(pts), fill=fill,
                    width=max(1, int(width * self.S)), joint=joint)

    def rrect(self, x0, y0, x1, y1, r, fill=None, outline=None, width=1.0):
        self.d.rounded_rectangle(
            [x0 * self.S, y0 * self.S, x1 * self.S, y1 * self.S],
            radius=r * self.S, fill=fill, outline=outline,
            width=max(1, int(width * self.S)))

    def arc(self, cx, cy, rx, ry, a0, a1, fill, width=1.0):
        self.d.arc([(cx - rx) * self.S, (cy - ry) * self.S,
                    (cx + rx) * self.S, (cy + ry) * self.S],
                   a0, a1, fill=fill, width=max(1, int(width * self.S)))

    def text(self, xy, s, fnt, fill, anchor="la", stroke=0, stroke_fill=None):
        self.d.text((xy[0] * self.S, xy[1] * self.S), s, font=fnt, fill=fill,
                    anchor=anchor, stroke_width=int(stroke * self.S),
                    stroke_fill=stroke_fill)

    def paste(self, img: Image.Image, pos=(0, 0), mask=None):
        self.img.alpha_composite(img, (int(pos[0]), int(pos[1])), mask)

    def result(self, w=None, h=None):
        out = self.img
        if w is not None and h is not None and out.size != (w, h):
            out = self.img.resize((w, h), Image.LANCZOS)
        return out


# ---------------------------------------------------------------------------
# post FX
# ---------------------------------------------------------------------------
def alpha_of(img):
    return img.getchannel("A")


def dilated_outline(img, width_px, color=INK):
    """Return an image with a dilated silhouette in `color`."""
    a = alpha_of(img)
    k = int(width_px) * 2 + 1
    grown = a.filter(ImageFilter.MaxFilter(k))
    out = Image.new("RGBA", img.size, color)
    out.putalpha(grown)
    return out


def outline_figure(img, width_px, color=INK):
    """Composite a unified outer contour under the figure."""
    base = Image.new("RGBA", img.size, (0, 0, 0, 0))
    base.alpha_composite(dilated_outline(img, width_px, color))
    base.alpha_composite(img)
    return base


def erode_alpha(img, width_px):
    a = alpha_of(img)
    k = int(width_px) * 2 + 1
    return a.filter(ImageFilter.MinFilter(k))


def shade_vertical(img, top=1.06, bottom=0.78, x_bias=0.0):
    """Multiply a vertical gradient into RGB, keep alpha. x_bias shifts it."""
    arr = np.asarray(img).astype(np.float32)
    h, w = arr.shape[:2]
    yy = np.linspace(0.0, 1.0, h)[:, None]
    xx = np.linspace(0.0, 1.0, w)[None, :]
    g = top + (bottom - top) * (yy * 1.0 + (xx - 0.5) * x_bias)
    arr[..., :3] *= g[..., None]
    arr[..., :3] = np.clip(arr[..., :3], 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def rim_light(img, color, strength=0.75, width_px=5, w_bottom=0.0,
              w_top=0.0, w_left=0.0, w_right=0.0, inset=0):
    """Add a directional edge light derived from the alpha contour.

    weights are relative; use e.g. w_bottom=0.8, w_left=0.5 for a warm
    under-light from the lower left. inset keeps the ink outline black.
    """
    a0 = alpha_of(img)
    if inset:
        a = np.asarray(erode_alpha(img, inset)).astype(np.float32) / 255.0
        er = np.asarray(erode_alpha(img, inset + width_px)).astype(np.float32) / 255.0
    else:
        a = np.asarray(a0).astype(np.float32) / 255.0
        er = np.asarray(erode_alpha(img, width_px)).astype(np.float32) / 255.0
    edge = np.clip(a - er, 0, 1)
    h, w = edge.shape
    yy = np.linspace(0.0, 1.0, h)[:, None]
    xx = np.linspace(0.0, 1.0, w)[None, :]
    dirw = (0.10 + w_bottom * yy + w_top * (1.0 - yy)
            + w_left * (1.0 - xx) + w_right * xx)
    mask = edge * np.clip(dirw, 0, 1) * strength
    ov = Image.new("RGBA", img.size, color)
    ov.putalpha(Image.fromarray((mask * 255).astype(np.uint8), "L"))
    out = img.copy()
    out.alpha_composite(ov)
    return out


def finish_figure(img, outline=6, top=1.04, bottom=0.84, x_bias=0.0,
                  rims=None, grain_amt=5, outline_color=INK):
    """Downsample-independent finishing: contour, gradient, rim lights, grain."""
    out = outline_figure(img, outline, outline_color)
    out = shade_vertical(out, top, bottom, x_bias)
    for color, strength, width, wb, wt, wl, wr in (rims or []):
        out = rim_light(out, color, strength, width, wb, wt, wl, wr,
                        inset=outline + 3)
    if grain_amt:
        out = grain(out, grain_amt)
    return out


def grain(img, amount=10, seed=7):
    rng = np.random.default_rng(seed)
    arr = np.asarray(img).astype(np.int16)
    h, w = arr.shape[:2]
    n = rng.normal(0, amount, (h, w, 1))
    arr[..., :3] = np.clip(arr[..., :3] + n, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def glow_layer(size, blobs, blur=18):
    """blobs: list of (cx, cy, radius, color, alpha)"""
    w, h = size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for cx, cy, r, c, a in blobs:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rgba(c, a))
    return layer.filter(ImageFilter.GaussianBlur(blur))


def paste_glow(base: Image.Image, blobs, blur=18):
    layer = glow_layer(base.size, blobs, blur)
    out = base.copy()
    out.alpha_composite(layer)
    return out


def rotate_pts(pts, cx, cy, deg):
    r = math.radians(deg)
    ca, sa = math.cos(r), math.sin(r)
    return [(cx + (x - cx) * ca - (y - cy) * sa,
             cy + (x - cx) * sa + (y - cy) * ca) for x, y in pts]


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path
