class_name ThemeKit
extends RefCounted

# Palette sampled from local-only reference frames (region medians) and
# re-authored as flat colours; every asset is drawn by this project itself.

# panel + frame
const FRAME_TOP := Color("0d3a68")
const FRAME_BOTTOM := Color("082c52")
const FRAME_RIM := Color("17567a")
const FRAME_RIM_DEEP := Color("0b2855")
const PANEL_TOP := Color("7baad3")
const PANEL_MID := Color("9cc3ec")
const PANEL_MID2 := Color("9cc3ec")
const PANEL_BOTTOM := Color("689bcd")
const PANEL_MID_POS := 0.155
const PANEL_MID2_POS := 0.76
const HEADER_TOP := Color("0b2d55")
const HEADER_BOTTOM := Color("1b3a63")

# popup
const POPUP_TOP := Color(0.160, 0.236, 0.416, 0.955)
const POPUP_BOTTOM := Color(0.135, 0.208, 0.388, 0.955)
const POPUP_MID := Color(0.148, 0.222, 0.402, 0.955)
const POPUP_BORDER := Color("7ea6d9")
const POPUP_INNER := Color(0.165, 0.247, 0.435, 0.96)

# text
const TEXT_WHITE := Color("f4fbff")
const TEXT_VALUE := Color("3f6fb0")
const TEXT_LABEL := Color("4a80c8")
const TEXT_INK := Color("2f5f9f")
const TEXT_GOLD := Color("f7ce52")
const TEXT_OUTLINE := Color("1b3f7a")
const TEXT_OUTLINE_DARK := Color("122b4c")
const TEXT_TIP := Color("f6fbff")

# buttons (top / bottom / border)
const BLUE_TOP := Color("5db0f3")
const BLUE_BOTTOM := Color("47a2ef")
const BLUE_BORDER := Color("1e4f9e")
const GOLD_TOP := Color("e6c63a")
const GOLD_BOTTOM := Color("e5c02c")
const GOLD_BORDER := Color("9a6416")
const GOLD_TEXT := Color("5a380c")
const CYAN_TOP := Color("6edde0")
const CYAN_BOTTOM := Color("2fc0bc")
const CYAN_BORDER := Color("1c8b9c")
const IDLE_TOP := Color("74a8d6")
const IDLE_BOTTOM := Color("4a88c8")
const IDLE_BORDER := Color("2a5f9f")
const DISABLED_TOP := Color("a9b7c9")
const DISABLED_BOTTOM := Color("7c8da6")
const DISABLED_BORDER := Color("55657e")

# bars
const BAR_EMPTY_TOP := Color("7399d1")
const BAR_EMPTY_BOTTOM := Color("668ec8")
const EXP_TOP := Color("7ddcb2")
const EXP_BOTTOM := Color("3cbe8e")
const VIGOR_TOP := Color("e08ff4")
const VIGOR_BOTTOM := Color("c36eec")

# icons / accents
const HEART := Color("f35f7c")
const DROP := Color("5aaaf7")
const ARROW_UP := Color("f7c63e")
const SHIELD := Color("f58c3e")
const BOLT := Color("3fd084")
const SPIRIT := Color("d67be8")
const PIE_YELLOW := Color("f5cc6a")
const PIE_TEAL := Color("19dca5")
const PIE_RED := Color("de6c84")
const PIE_ORANGE := Color("eda163")
const PIE_RIM := Color("25406e")
const PIE_RIM_LIGHT := Color("9fb9e6")
const TOOLTIP_BG := Color(0.118, 0.204, 0.353, 0.95)
const TOOLTIP_BORDER := Color("e9c56a")
const TOAST_BG := Color(0.07, 0.16, 0.30, 0.92)
const TOAST_BORDER := Color("e9c56a")

static var _body_font: Font
static var _bold_font: Font
static var _title_font: Font
static var _tex_cache: Dictionary = {}


static func body_font() -> Font:
	if _body_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray([
			"PingFang SC", "Hiragino Sans GB", "Heiti SC", "Noto Sans CJK SC",
			"Source Han Sans SC", "Microsoft YaHei", "sans-serif",
		])
		f.font_weight = 500
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		_body_font = f
	return _body_font


static func bold_font() -> Font:
	if _bold_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray([
			"PingFang SC", "Hiragino Sans GB", "Heiti SC", "Noto Sans CJK SC",
			"Source Han Sans SC", "Microsoft YaHei", "sans-serif",
		])
		f.font_weight = 700
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		_bold_font = f
	return _bold_font


static func title_font() -> Font:
	if _title_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray([
			"Xingkai SC", "STKaiti", "Kaiti SC", "Kaiti TC", "Songti SC", "STSong",
			"Noto Serif CJK SC", "serif",
		])
		f.font_weight = 700
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_title_font = f
	return _title_font


static func tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	return _tex_cache[path]


static func ui_tex(name: String) -> Texture2D:
	return tex("res://assets/ui/%s.png" % name)


static func icon_tex(name: String) -> Texture2D:
	return tex("res://assets/icons/%s.svg" % name)


static func make_label(
		parent: Node,
		text: String,
		font_size: int,
		color: Color,
		pos: Vector2,
		size_px: Vector2,
		align: int = HORIZONTAL_ALIGNMENT_LEFT,
		font: Font = null,
		outline_size: int = 0,
		outline_color: Color = Color(0.1, 0.24, 0.47, 0.9)
	) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = size_px
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f: Font = font if font != null else body_font()
	l.add_theme_font_override("font", f)
	var ls := LabelSettings.new()
	ls.font = f
	ls.font_size = font_size
	ls.font_color = color
	if outline_size > 0:
		ls.outline_size = outline_size
		ls.outline_color = outline_color
		ls.shadow_size = 0
	l.label_settings = ls
	parent.add_child(l)
	return l


static func draw_text_c(
		ci: CanvasItem,
		font: Font,
		center: Vector2,
		text: String,
		font_size: int,
		color: Color,
		outline_size: int = 0,
		outline_color: Color = Color(0.1, 0.24, 0.47, 0.9)
	) -> void:
	# Draws a single line of text centred on `center` (both axes).
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var asc: float = font.get_ascent(font_size)
	var desc: float = font.get_descent(font_size)
	var base := Vector2(center.x - w * 0.5, center.y + (asc - desc) * 0.5)
	if outline_size > 0:
		ci.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, outline_color)
	ci.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func draw_text_r(
		ci: CanvasItem,
		font: Font,
		right_center: Vector2,
		text: String,
		font_size: int,
		color: Color,
		outline_size: int = 0,
		outline_color: Color = Color(0.1, 0.24, 0.47, 0.9)
	) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var asc: float = font.get_ascent(font_size)
	var desc: float = font.get_descent(font_size)
	var base := Vector2(right_center.x - w, right_center.y + (asc - desc) * 0.5)
	if outline_size > 0:
		ci.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, outline_color)
	ci.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func format_int(n: int) -> String:
	return str(n)


static func format_grouped(n: int) -> String:
	var s := str(n)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out
