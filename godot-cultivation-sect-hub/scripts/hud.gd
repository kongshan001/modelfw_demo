extends CanvasLayer
## 回焰坪 · HUD art preview (T-20261129-008).
## DARK ink-lacquer UI, exactly 5 top items, 1 right "事务", 1 quest banner,
## 4 equal bottom nav, collapsible local chat, max 3 red dots (claimable only).
## No clicks / values / save here — T-20261129-009 owns interaction.

const ART := "res://assets/art/"
const FONT_SERIF: Font = preload("res://assets/fonts/NotoSerifSC-Bold.otf")
const FONT_SERIF_BLACK: Font = preload("res://assets/fonts/NotoSerifSC-Black.otf")
const FONT_SANS: Font = preload("res://assets/fonts/NotoSansSC-Regular.otf")
const FONT_SANS_B: Font = preload("res://assets/fonts/NotoSansSC-Bold.otf")

const INK := Color("1c2422")
const PAPER := Color("efe6d2")
const PAPER_HI := Color("faf5e7")
const JADE := Color("8fb7a8")
const JADE_HI := Color("c4e0d3")
const GOLD := Color("d9a441")
const GOLD_HI := Color("f7d185")
const EMBER := Color("c84b31")

var t := 0.0
var dots: Array = []
var root: Control
var tex_cache: Dictionary = {}


func _ready() -> void:
	layer = 3
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build()
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	_update_dots()


func set_time(v: float) -> void:
	t = v
	_update_dots()


func _tex(path: String) -> Texture2D:
	if tex_cache.has(path):
		return tex_cache[path]
	var t2: Texture2D = load(ART + path)
	tex_cache[path] = t2
	return t2


func _nine(path: String, x: float, y: float, w: float, h: float,
		ml: int, mt: int, mr: int, mb: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = _tex(path)
	n.patch_margin_left = ml
	n.patch_margin_top = mt
	n.patch_margin_right = mr
	n.patch_margin_bottom = mb
	n.position = Vector2(x, y)
	n.size = Vector2(w, h)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(n)
	return n


func _texrect(path: String, x: float, y: float, w: float, h: float) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture = _tex(path)
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r


func _label(text: String, x: float, y: float, w: float, h: float, fnt: Font,
		fs: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.add_theme_font_override("font", fnt)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color("141c1a"))
		l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


func _dot(x: float, y: float) -> TextureRect:
	var d := TextureRect.new()
	d.texture = _tex("ui/ui_red_dot.png")
	d.position = Vector2(x, y)
	d.size = Vector2(20, 20)
	d.pivot_offset = Vector2(10, 10)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(d)
	dots.append({"node": d, "phase": float(dots.size()) * 0.7})
	return d


func _chip(x: float, y: float, w: float, icon: String, label: String, value: String) -> void:
	_nine("ui/ui_chip_dark.png", x, y, w, 76, 24, 16, 24, 16)
	_texrect(icon, x + 14, y + 12, 52, 52)
	_label(label, x + 76, y + 4, w - 84, 34, FONT_SANS, 30, JADE)
	_label(value, x + 76, y + 34, w - 84, 38, FONT_SANS_B, 34, PAPER_HI)


func _build() -> void:
	# full-width fades keep the dark UI readable over the dawn scene (not cards)
	var top := _texrect("ui/ui_top_fade.png", 0, 0, 1080, 520)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bot := _texrect("ui/ui_bottom_fade.png", 0, 1920, 1080, 480)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# ---- top: exactly 5 items ------------------------------------------------
	var frame := _texrect("ui/ui_avatar_frame.png", 24, 92, 120, 120)
	var av := _texrect("avatars/avatar_player_256.png", 36, 104, 96, 96)
	_label("炼气七层", 152, 96, 330, 52, FONT_SERIF_BLACK, 38, PAPER_HI, HORIZONTAL_ALIGNMENT_LEFT, 0)
	# T-20261130-010: 30px subtitle over the dawn sky needs an outline + lighter jade
	# (JADE alone measured ~1.7:1 against the sky at 1080p).
	_label("拾烬宗 · 新任执事", 154, 148, 330, 38, FONT_SANS, 30, JADE_HI,
		HORIZONTAL_ALIGNMENT_LEFT, 2)
	_chip(500, 112, 260, "ui/icon_lingshi.png", "灵石", "1,280")
	_chip(776, 112, 260, "ui/icon_xianghuo.png", "香火", "310")
	_chip(36, 216, 300, "ui/icon_power.png", "战力", "12,480")
	_chip(352, 216, 420, "ui/icon_lingchao.png", "灵潮", "02:14:36")

	# ---- right: one "事务" (no icon farm) -----------------------------------
	_nine("ui/ui_panel_dark.png", 918, 360, 132, 132, 32, 32, 32, 32)
	_texrect("ui/icon_affairs.png", 946, 376, 76, 76)
	_label("事务", 918, 448, 132, 38, FONT_SANS_B, 30, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_dot(1030, 368)

	# ---- quest banner (one only) -------------------------------------------
	_nine("ui/ui_banner_quest.png", 36, 1896, 1008, 132, 40, 32, 40, 32)
	_texrect("ui/icon_questknot.png", 60, 1926, 72, 72)
	_label("宗门初立 · 大殿领香火 1/3", 152, 1918, 760, 88, FONT_SANS_B, 32, PAPER_HI)
	_texrect("ui/icon_arrow.png", 940, 1940, 44, 44)
	_dot(994, 1906)

	# ---- collapsible local chat (collapsed state) ---------------------------
	_nine("ui/ui_chat_pill.png", 36, 1740, 456, 132, 40, 32, 40, 32)
	_label("山门闲话 · 本地", 88, 1752, 360, 40, FONT_SANS_B, 30, JADE)
	_label("守灯人：灯芯换过了。", 88, 1792, 380, 46, FONT_SANS, 30, PAPER)

	# ---- bottom: 4 equal nav ------------------------------------------------
	var nav := [
		{"icon": "ui/nav_taofa.png", "label": "讨伐", "dot": true},
		{"icon": "ui/nav_xianyou.png", "label": "仙友", "dot": false},
		{"icon": "ui/nav_beibao.png", "label": "背包", "dot": false},
		{"icon": "ui/nav_chucheng.png", "label": "出城", "dot": false},
	]
	for i in 4:
		var x := 24.0 + i * 252.0
		_texrect(nav[i]["icon"], x + 84, 2064, 72, 72)
		_label(nav[i]["label"], x, 2172, 240, 50, FONT_SANS_B, 36, PAPER,
			HORIZONTAL_ALIGNMENT_CENTER)
		if nav[i]["dot"]:
			_dot(x + 172, 2058)

	_update_dots()


func _update_dots() -> void:
	for d in dots:
		var n: TextureRect = d["node"]
		var pulse := 0.5 + 0.5 * sin(t * TAU / 1.2 + float(d["phase"]))
		n.scale = Vector2(0.9 + 0.1 * pulse, 0.9 + 0.1 * pulse)
		n.modulate = Color(1, 1, 1, 0.82 + 0.18 * pulse)
