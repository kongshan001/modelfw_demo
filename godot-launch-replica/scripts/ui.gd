extends CanvasLayer
## 灯湾旅店 · UI（T-008 美术整改版）：羊皮纸 + 木框 9-slice + 手绘图标图集 + OFL 中文字体。
## 1280×720 设计稿；正文 ≥16px、按钮 ≥48px、HUD ≤20% 屏、文本对比 ≥4.5:1。
## 世界调色（暖冷/暗角）在独立 grade 层（layer 2），不污染 HUD（layer 3）。

signal start_requested
signal restart_requested
signal cook_requested
signal close_cooking_requested
signal next_day_requested

const TEX_PANEL := "res://assets/art/ui_panel.png"
const TEX_PANEL_DARK := "res://assets/art/ui_panel_dark.png"
const TEX_BUTTON := "res://assets/art/ui_button.png"
const TEX_BUTTON_HOVER := "res://assets/art/ui_button_hover.png"
const TEX_ICONS := "res://assets/art/ui_icons.png"
const TEX_VIGNETTE := "res://assets/art/ui_vignette.png"
const TEX_GRADE := "res://assets/art/ui_grade.png"
const ICON_CELL := 128
const ICON_GRID := 8

const C_INK := Color("#3d2b1c")
const C_MUTED := Color("#5a4430")
const C_CREAM := Color("#f6ecd8")
const C_GOLD := Color("#d9a441")
const C_DARK := Color("#2a2018")
const C_WOOD := Color("#5b3d27")
const C_GREEN := Color("#446b2c")
const C_RED := Color("#a83a2e")

const ICON_INDEX := {
	"heart": 0, "bowl": 1, "bolt": 2, "smile": 3,
	"soup": 4, "fish_dish": 5, "platter": 6, "radish": 7,
	"tomato": 8, "herb": 9, "fish": 10, "egg": 11,
	"coin": 12, "pot": 13, "tray": 14, "clock": 15,
	"pin": 16, "fire": 17, "star": 18, "bag": 19,
	"mug": 20, "bread": 21, "cheese": 22, "lantern": 23, "bow": 24,
}

var main
var sim

var grade_layer: CanvasLayer
var overlay: ColorRect
var flash_rect: ColorRect
var vignette: TextureRect
var root: Control
var hud: Control
var title_panel: Control
var day_end_panel: Control
var result_panel: Control
var cooking_panel: Control
var tips_panel: Control

var day_label: Label
var gold_label: Label
var gold_bar: ProgressBar
var served_label: Label
var hotbar_counts: Array[Label] = []
var hotbar_ingredients: Label
var meters: Array[MeterBadge] = []
var minimap: MiniMap
var prompt_panel: PanelContainer
var prompt_label: Label
var prompt_key: Label
var toast_label: Label
var debug_label: Label
var bubbles: Array[Dictionary] = []
var theme: Theme

var selected_recipe := "soup"
var recipe_buttons: Array[Button] = []
var info_label: Label
var carry_label: Label
var ingredient_labels := {}
var cook_progress_bar: ProgressBar
var cook_progress_label: Label
var cook_button: Button
var cooking_busy := false
var tips_timer := 0.0

var _icon_cache := {}
var _panel_tex: Texture2D
var _panel_dark_tex: Texture2D


func setup(p_main) -> void:
	main = p_main
	sim = main.sim
	layer = 3
	_build_grade_layer()
	_build_theme()
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)

	flash_rect = ColorRect.new()
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	hud = Control.new()
	hud.name = "HUD"
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	_build_hud()
	_build_bubbles()

	_build_title()
	_build_day_end()
	_build_result()
	_build_cooking()

	title_panel.visible = false
	day_end_panel.visible = false
	result_panel.visible = false
	cooking_panel.visible = false
	hud.visible = false


func _build_grade_layer() -> void:
	grade_layer = CanvasLayer.new()
	grade_layer.name = "WorldGrade"
	grade_layer.layer = 2
	add_child(grade_layer)
	overlay = ColorRect.new()
	overlay.color = Color(1, 1, 1, 1)
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	overlay.material = mul
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_layer.add_child(overlay)
	var grade := TextureRect.new()
	grade.texture = load(TEX_GRADE)
	grade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grade.stretch_mode = TextureRect.STRETCH_SCALE
	grade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gmul := CanvasItemMaterial.new()
	gmul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	grade.material = gmul
	grade_layer.add_child(grade)
	vignette = TextureRect.new()
	vignette.texture = load(TEX_VIGNETTE)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_layer.add_child(vignette)


func _build_theme() -> void:
	theme = Theme.new()
	theme.default_font = InnAssets.ui_font()
	theme.default_font_size = 18


# ---------------------------------------------------------------- 素材/样式

func _icon(name: String) -> Texture2D:
	if _icon_cache.has(name):
		return _icon_cache[name]
	var idx: int = ICON_INDEX.get(name, 0)
	var at := AtlasTexture.new()
	at.atlas = load(TEX_ICONS)
	at.region = Rect2((idx % ICON_GRID) * ICON_CELL, int(idx / float(ICON_GRID)) * ICON_CELL, ICON_CELL, ICON_CELL)
	at.filter_clip = true
	_icon_cache[name] = at
	return at


func _icon_rect(name: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _icon(name)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _panel_style(dark := false, content := 22) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(TEX_PANEL_DARK if dark else TEX_PANEL)
	var m := 28 if not dark else 20
	sb.texture_margin_left = m
	sb.texture_margin_right = m
	sb.texture_margin_top = m
	sb.texture_margin_bottom = m
	sb.content_margin_left = content + 4
	sb.content_margin_right = content + 4
	sb.content_margin_top = content
	sb.content_margin_bottom = content
	return sb


func _panel(dark := false, content := 22) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style(dark, content))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _label(text: String, size := 18, color := C_INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, size := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", C_CREAM)
	b.add_theme_color_override("font_hover_color", Color("#ffe6b0"))
	b.add_theme_color_override("font_pressed_color", Color("#d8c39a"))
	b.add_theme_color_override("font_disabled_color", Color(0.72, 0.66, 0.56, 1))
	var normal := _button_style(load(TEX_BUTTON), 18, 10)
	var hover := _button_style(load(TEX_BUTTON_HOVER), 18, 10)
	hover.modulate_color = Color(1.1, 1.05, 0.95)
	var pressed := _button_style(load(TEX_BUTTON), 18, 10)
	pressed.modulate_color = Color(0.82, 0.78, 0.72)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", _button_style(load(TEX_BUTTON), 18, 10, Color(0.62, 0.6, 0.56)))
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	return b


func _button_style(tex: Texture2D, m: int, content: int, mod := Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = m
	sb.texture_margin_right = m
	sb.texture_margin_top = m
	sb.texture_margin_bottom = m
	sb.content_margin_left = content + 10
	sb.content_margin_right = content + 10
	sb.content_margin_top = content
	sb.content_margin_bottom = content
	sb.modulate_color = mod
	return sb


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	# 左上：日/金币/进度（带图标）
	var top_left := _panel(false, 18)
	top_left.position = Vector2(16, 14)
	top_left.custom_minimum_size = Vector2(292, 0)
	hud.add_child(top_left)
	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 5)
	top_left.add_child(tl_box)
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	row1.add_child(_icon_rect("clock", 22))
	day_label = _label("第 1 天 · 08:00", 19, C_INK)
	row1.add_child(day_label)
	tl_box.add_child(row1)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	row2.add_child(_icon_rect("coin", 22))
	gold_label = _label("金币 0 / 150", 18, C_WOOD)
	row2.add_child(gold_label)
	tl_box.add_child(row2)
	gold_bar = ProgressBar.new()
	gold_bar.custom_minimum_size = Vector2(252, 9)
	gold_bar.max_value = 100.0
	gold_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#6b543a")
	bar_bg.set_corner_radius_all(4)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = C_GOLD
	bar_fill.set_corner_radius_all(4)
	gold_bar.add_theme_stylebox_override("background", bar_bg)
	gold_bar.add_theme_stylebox_override("fill", bar_fill)
	tl_box.add_child(gold_bar)
	served_label = _label("服务 0 位 · 心情 70", 14, C_MUTED)
	tl_box.add_child(served_label)

	# 右上：操作提示（前 32s 后自动收起）
	tips_panel = _panel(false, 16)
	tips_panel.position = Vector2(972, 14)
	tips_panel.custom_minimum_size = Vector2(292, 0)
	hud.add_child(tips_panel)
	var tr_box := VBoxContainer.new()
	tr_box.add_theme_constant_override("separation", 2)
	tips_panel.add_child(tr_box)
	var tip_head := HBoxContainer.new()
	tip_head.add_theme_constant_override("separation", 8)
	tip_head.add_child(_icon_rect("lantern", 20))
	tip_head.add_child(_label("操作提示", 15, C_WOOD))
	tr_box.add_child(tip_head)
	tr_box.add_child(_label("WASD 移动 · Shift 冲刺 · E 互动", 14, C_INK))
	tr_box.add_child(_label("按住左键瞄准水面，松开射鱼", 14, C_INK))
	tr_box.add_child(_label("客人点单 → 灶台烹饪 → 上菜", 14, C_INK))

	# 左下：4 个状态徽章（暗胶囊 + 图标 + 数值，不把文字画在草地上）
	var badge_meta := [
		["heart", Color("#d95f5f")], ["bowl", Color("#e0a244")],
		["bolt", Color("#6fb8d9")], ["smile", Color("#b98ad9")],
	]
	for i in 4:
		var badge := MeterBadge.new()
		badge.font = InnAssets.ui_font()
		badge.icon = _icon(badge_meta[i][0])
		badge.color = badge_meta[i][1]
		badge.custom_minimum_size = Vector2(64, 64)
		badge.position = Vector2(16 + i * 72, 642)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(badge)
		meters.append(badge)

	# 底部：快捷栏（4×96×62）
	var bar := _panel(true, 10)
	bar.position = Vector2(430, 634)
	bar.custom_minimum_size = Vector2(0, 0)
	hud.add_child(bar)
	var bar_box := HBoxContainer.new()
	bar_box.add_theme_constant_override("separation", 4)
	bar.add_child(bar_box)
	var dish_meta := [
		["蔬菜汤", "soup", "soup"], ["香草烤鱼", "fish", "fish_dish"], ["田园拼盘", "platter", "platter"], ["食材袋", "ing", "bag"],
	]
	for i in 4:
		var slot := _hotbar_slot(dish_meta[i][0], dish_meta[i][2])
		bar_box.add_child(slot)
		if i < 3:
			hotbar_counts.append(slot.get_meta("count_label"))
		else:
			hotbar_ingredients = slot.get_meta("count_label")

	# 右下：圆形小地图
	minimap = MiniMap.new()
	minimap.font = InnAssets.ui_font()
	minimap.position = Vector2(1114, 552)
	minimap.custom_minimum_size = Vector2(150, 150)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(minimap)

	# 交互提示
	prompt_panel = _panel(true, 10)
	prompt_panel.visible = false
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(prompt_panel)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	prompt_panel.add_child(ph)
	var key_chip := _panel(false, 5)
	key_chip.custom_minimum_size = Vector2(30, 28)
	ph.add_child(key_chip)
	prompt_key = _label("E", 16, C_WOOD)
	key_chip.add_child(prompt_key)
	prompt_label = _label("", 16, C_CREAM)
	ph.add_child(prompt_label)

	# 顶部提示条
	toast_label = _label("", 19, C_CREAM)
	toast_label.position = Vector2(220, 88)
	toast_label.size = Vector2(840, 34)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_outline_color", Color(0.14, 0.10, 0.07, 0.92))
	toast_label.add_theme_constant_override("outline_size", 9)
	toast_label.visible = true
	toast_label.modulate.a = 0.0
	hud.add_child(toast_label)

	debug_label = _label("", 13, Color(0.95, 0.95, 0.85, 0.9))
	debug_label.position = Vector2(16, 570)
	debug_label.visible = false
	hud.add_child(debug_label)


func _hotbar_slot(title: String, icon_name: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(96, 62)
	var sb := _panel_style(true, 4)
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	p.add_child(hb)
	hb.add_child(_icon_rect(icon_name, 34))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	hb.add_child(vb)
	vb.add_child(_label(title, 14, C_CREAM))
	var count := _label("×0", 18, Color.WHITE)
	vb.add_child(count)
	p.set_meta("count_label", count)
	return p


func _build_bubbles() -> void:
	for i in 3:
		var b := Panel.new()
		b.custom_minimum_size = Vector2(184, 62)
		b.size = Vector2(184, 62)
		var sb := _panel_style(false, 6)
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		b.add_theme_stylebox_override("panel", sb)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.visible = false
		hud.add_child(b)
		var name_label := _label("", 14, C_INK)
		name_label.position = Vector2(8, 3)
		name_label.size = Vector2(168, 20)
		b.add_child(name_label)
		var bg := ColorRect.new()
		bg.color = Color(0.62, 0.53, 0.4, 0.95)
		bg.position = Vector2(8, 32)
		bg.size = Vector2(168, 10)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bg)
		var fill := ColorRect.new()
		fill.color = C_GREEN
		fill.position = Vector2(8, 32)
		fill.size = Vector2(168, 10)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(fill)
		var patience := _label("", 14, C_MUTED)
		patience.position = Vector2(8, 44)
		patience.size = Vector2(168, 16)
		b.add_child(patience)
		bubbles.append({"panel": b, "name": name_label, "fill": fill, "patience": patience})


# ---------------------------------------------------------------- 标题 / 打烊 / 结算

func _build_title() -> void:
	title_panel = Control.new()
	title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_panel)
	var card := _panel(false, 26)
	card.position = Vector2(64, 96)
	card.custom_minimum_size = Vector2(500, 520)
	title_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_icon_rect("lantern", 52))
	head.add_child(_label("灯湾旅店", 50, C_WOOD))
	box.add_child(head)
	box.add_child(_label("Lantern Bay Inn · 轻度生存 × 旅店经营", 16, C_MUTED))
	var sep := HSeparator.new()
	box.add_child(sep)
	var desc := _label("你和合伙人守着一间湖边旅店。\n白天种菜、采香草、湖边射鱼，在灶台做饭；\n客人入座点单后上菜、结账、擦干净桌子。\n两天内赚够 150 金，也别忘了吃饭和休息。", 16, C_INK)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(440, 0)
	box.add_child(desc)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	for pair in [["heart", "健康"], ["bowl", "饱食"], ["bolt", "精力"], ["smile", "心情"]]:
		keys.add_child(_icon_rect(pair[0], 20))
		keys.add_child(_label(pair[1], 14, C_MUTED))
	box.add_child(keys)
	box.add_child(_label("WASD 移动 · E 互动 · 左键射鱼 · F 进食", 14, C_MUTED))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	box.add_child(spacer)
	var start := _button("开始营业（Enter）", 20)
	start.custom_minimum_size = Vector2(0, 50)
	start.pressed.connect(func() -> void: start_requested.emit())
	box.add_child(start)
	box.add_child(_label("原创致敬实现 · 参考视频只做机制拆解，资产/文案/UI 均为原创、CC0 或 OFL", 14, C_MUTED))


func _build_day_end() -> void:
	day_end_panel = Control.new()
	day_end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	day_end_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(day_end_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.06, 0.05, 0.36)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	day_end_panel.add_child(dim)
	var card := _panel(false, 26)
	card.position = Vector2(392, 190)
	card.custom_minimum_size = Vector2(496, 300)
	day_end_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	var title := _label("第 1 天 · 打烊", 36, C_WOOD)
	title.name = "Title"
	box.add_child(title)
	var body := _label("", 20, C_INK)
	body.name = "Body"
	box.add_child(body)
	var hint := _label("按 Enter 开始第 2 天", 16, C_MUTED)
	box.add_child(hint)
	var go := _button("继续营业（Enter）", 19)
	go.custom_minimum_size = Vector2(0, 48)
	go.pressed.connect(func() -> void: next_day_requested.emit())
	box.add_child(go)


func _build_result() -> void:
	result_panel = Control.new()
	result_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(result_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.08, 0.12, 0.48)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_panel.add_child(dim)
	var card := _panel(false, 26)
	card.position = Vector2(352, 158)
	card.custom_minimum_size = Vector2(576, 380)
	result_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	var title := _label("营业结算", 42, C_WOOD)
	title.name = "Title"
	box.add_child(title)
	var body := _label("", 19, C_INK)
	body.name = "Body"
	box.add_child(body)
	var hint := _label("按 R 再来一局", 16, C_MUTED)
	box.add_child(hint)
	var again := _button("再开一天（R）", 20)
	again.custom_minimum_size = Vector2(0, 50)
	again.pressed.connect(func() -> void: restart_requested.emit())
	box.add_child(again)


# ---------------------------------------------------------------- 烹饪面板

func _build_cooking() -> void:
	cooking_panel = Control.new()
	cooking_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	cooking_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(cooking_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.06, 0.04, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cooking_panel.add_child(dim)
	var card := _panel(false, 20)
	card.position = Vector2(210, 110)
	card.custom_minimum_size = Vector2(860, 500)
	cooking_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	head.add_child(_icon_rect("pot", 38))
	head.add_child(_label("生火做饭", 28, C_WOOD))
	var sub := _label("挑一个菜谱，凑齐食材就能出锅。做好的菜会放进托盘，最多 4 份。", 15, C_MUTED)
	head.add_child(sub)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.custom_minimum_size = Vector2(0, 330)
	box.add_child(cols)

	var recipe_col := VBoxContainer.new()
	recipe_col.custom_minimum_size = Vector2(270, 0)
	recipe_col.add_theme_constant_override("separation", 6)
	cols.add_child(recipe_col)
	recipe_col.add_child(_label("菜谱（1 / 2 / 3 选择）", 16, C_WOOD))
	for i in InnSim.DISH_ORDER.size():
		var id: String = InnSim.DISH_ORDER[i]
		var b := _button("", 16)
		b.custom_minimum_size = Vector2(270, 78)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = _icon(["soup", "fish_dish", "platter"][i])
		b.expand_icon = false
		b.add_theme_constant_override("h_separation", 10)
		b.pressed.connect(func() -> void: select_recipe(i))
		recipe_col.add_child(b)
		recipe_buttons.append(b)

	var ing_col := VBoxContainer.new()
	ing_col.custom_minimum_size = Vector2(268, 0)
	ing_col.add_theme_constant_override("separation", 4)
	cols.add_child(ing_col)
	ing_col.add_child(_label("食材", 16, C_WOOD))
	var ing_icons := {"radish": "radish", "tomato": "tomato", "herb": "herb", "fish": "fish", "egg": "egg"}
	for id in InnSim.INGREDIENT_NAMES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_icon_rect(ing_icons[id], 26))
		row.add_child(_label(InnSim.INGREDIENT_NAMES[id], 16, C_INK))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(spacer)
		var cnt := _label("0", 18, C_WOOD)
		row.add_child(cnt)
		ing_col.add_child(row)
		ingredient_labels[id] = cnt
	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 8)
	ing_col.add_child(spacer2)
	var carry_row := HBoxContainer.new()
	carry_row.add_theme_constant_override("separation", 8)
	carry_row.add_child(_icon_rect("tray", 24))
	carry_label = _label("托盘 0 / 4", 16, C_MUTED)
	carry_row.add_child(carry_label)
	ing_col.add_child(carry_row)

	var info_col := VBoxContainer.new()
	info_col.custom_minimum_size = Vector2(250, 0)
	info_col.add_theme_constant_override("separation", 4)
	cols.add_child(info_col)
	info_col.add_child(_label("说明", 16, C_WOOD))
	info_label = _label("", 16, C_INK)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size = Vector2(210, 150)
	var info_head := HBoxContainer.new()
	info_head.add_theme_constant_override("separation", 8)
	info_head.add_child(_icon_rect("star", 30))
	info_head.add_child(info_label)
	info_col.add_child(info_head)
	info_col.add_child(_label("小提示：客人点单后先看需求，\n缺什么就去种/采/钓/收。", 14, C_MUTED))

	cook_progress_bar = ProgressBar.new()
	cook_progress_bar.custom_minimum_size = Vector2(0, 14)
	cook_progress_bar.show_percentage = false
	cook_progress_bar.visible = false
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color("#6b543a")
	pb_bg.set_corner_radius_all(6)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = C_GOLD
	pb_fill.set_corner_radius_all(6)
	cook_progress_bar.add_theme_stylebox_override("background", pb_bg)
	cook_progress_bar.add_theme_stylebox_override("fill", pb_fill)
	box.add_child(cook_progress_bar)
	cook_progress_label = _label("烹饪中…", 15, C_MUTED)
	cook_progress_label.visible = false
	box.add_child(cook_progress_label)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	box.add_child(foot)
	var hint := _label("[1/2/3] 选择菜谱    [Enter] 烹饪    [Esc] 关闭", 14, C_MUTED)
	foot.add_child(hint)
	var stretch := Control.new()
	stretch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(stretch)
	var close_b := _button("关闭", 18)
	close_b.custom_minimum_size = Vector2(112, 50)
	close_b.pressed.connect(func() -> void: close_cooking_requested.emit())
	foot.add_child(close_b)
	cook_button = _button("烹饪", 18)
	cook_button.custom_minimum_size = Vector2(156, 50)
	cook_button.pressed.connect(func() -> void: cook_requested.emit())
	foot.add_child(cook_button)

	select_recipe(0)


func open_cooking() -> void:
	cooking_panel.visible = true
	tips_panel.visible = false
	cooking_busy = false
	cook_button.disabled = false
	cook_progress_bar.visible = false
	cook_progress_label.visible = false
	_refresh_cooking()
	select_recipe(InnSim.DISH_ORDER.find(selected_recipe) if selected_recipe != "" else 0)


func close_cooking() -> void:
	cooking_panel.visible = false
	cooking_busy = false
	hide_prompt()


func is_modal_open() -> bool:
	return cooking_panel.visible


func select_recipe(index: int) -> void:
	index = clampi(index, 0, InnSim.DISH_ORDER.size() - 1)
	selected_recipe = InnSim.DISH_ORDER[index]
	for i in recipe_buttons.size():
		var b := recipe_buttons[i]
		var id: String = InnSim.DISH_ORDER[i]
		var data: Dictionary = InnSim.RECIPES[id]
		var ing_text := _recipe_ingredients_text(id)
		b.text = "%s   %d 金\n%s" % [data["name"], int(data["price"]), ing_text]
		var active := i == index
		var normal := _button_style(load(TEX_BUTTON_HOVER if active else TEX_BUTTON), 18, 10)
		if active:
			normal.modulate_color = Color(1.16, 1.08, 0.9)
		else:
			normal.modulate_color = Color(0.92, 0.9, 0.88)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", normal)
		var recipe: Dictionary = InnSim.RECIPES[selected_recipe]
		info_label.text = "售价 %d 金\n饱食 +%d\n需要 %s" % [int(recipe["price"]), int(recipe["hunger"]), _recipe_ingredients_text(selected_recipe)]
	_refresh_cooking()


func _recipe_ingredients_text(id: String) -> String:
	var recipe: Dictionary = InnSim.RECIPES[id]
	var need: Dictionary = recipe["ingredients"]
	var parts: Array[String] = []
	for ing in need:
		parts.append("%s×%d" % [InnSim.INGREDIENT_NAMES[ing], int(need[ing])])
	return "、".join(parts)


func _refresh_cooking() -> void:
	if ingredient_labels.is_empty():
		return
	for id in ingredient_labels:
		ingredient_labels[id].text = "%d" % sim.ingredient_count(id)
	carry_label.text = "托盘 %d / %d" % [sim.total_dishes(), InnSim.CARRY_MAX]


func set_cooking_state(busy: bool, _recipe: String) -> void:
	cooking_busy = busy
	cook_button.disabled = busy
	cook_progress_bar.visible = busy
	cook_progress_label.visible = busy
	if busy:
		cook_progress_bar.value = 0.0


func set_cook_progress(ratio: float) -> void:
	cook_progress_bar.value = clampf(ratio, 0.0, 1.0) * 100.0


# ---------------------------------------------------------------- 状态更新

func update_hud(p_sim) -> void:
	if p_sim == null:
		return
	day_label.text = "第 %d 天 · %s" % [p_sim.day, p_sim.time_text()]
	gold_label.text = "金币 %d / %d" % [p_sim.gold, InnSim.GOAL_GOLD]
	gold_bar.value = p_sim.gold_progress() * 100.0
	served_label.text = "服务 %d 位 · 心情 %d" % [p_sim.served, int(p_sim.mood)]
	meters[0].value = p_sim.health
	meters[1].value = p_sim.hunger
	meters[2].value = p_sim.energy
	meters[3].value = p_sim.mood
	for m in meters:
		m.queue_redraw()
	hotbar_counts[0].text = "×%d" % p_sim.dish_count("soup")
	hotbar_counts[1].text = "×%d" % p_sim.dish_count("fish")
	hotbar_counts[2].text = "×%d" % p_sim.dish_count("platter")
	var ing_total := 0
	for id in p_sim.ingredients:
		ing_total += int(p_sim.ingredients[id])
	hotbar_ingredients.text = "×%d" % ing_total
	if minimap != null:
		minimap.player_ref = main.player
		minimap.queue_redraw()
	if cooking_panel.visible:
		_refresh_cooking()
	if debug_label.visible:
		debug_label.text = "FPS %d · DC %d · 状态 %s · 天数 %.0f%% · 客人 %d" % [
			Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			p_sim.state, p_sim.day_t() * 100.0, main.guests.size(),
		]
	# 操作提示只在前 32 秒出现
	if tips_panel.visible:
		tips_timer -= 0.1
		if tips_timer <= 0.0:
			tips_panel.visible = false
	# 世界暖冷分级（不染 UI；夜色由 toon/water shader 完成）
	var dusk := smoothstep(0.62, 1.0, p_sim.day_t()) * (0.55 if p_sim.day <= 1 else 0.3)
	overlay.color = Color(1, 1, 1).lerp(Color(1.0, 0.94, 0.86), dusk * 0.5)


func set_prompt(text: String, screen_pos: Vector2, available: bool) -> void:
	if cooking_panel.visible or text == "":
		hide_prompt()
		return
	prompt_key.text = "E" if available else "·"
	prompt_label.text = text
	prompt_label.add_theme_color_override("font_color", C_CREAM if available else Color(0.8, 0.74, 0.64))
	prompt_panel.visible = true
	prompt_panel.reset_size()
	var pos := screen_pos + Vector2(0, -18)
	pos.x = clampf(pos.x - prompt_panel.size.x * 0.5, 30.0, 1280.0 - prompt_panel.size.x - 30.0)
	pos.y = clampf(pos.y, 60.0, 620.0)
	prompt_panel.position = pos


func hide_prompt() -> void:
	if prompt_panel != null:
		prompt_panel.visible = false


func sync_bubbles(guests: Array, cam: Camera3D) -> void:
	var used := 0
	for g in guests:
		if used >= bubbles.size():
			break
		if not is_instance_valid(g):
			continue
		var data: Dictionary = g.get_bubble_data()
		if not data.get("visible", false):
			continue
		var bubble: Dictionary = bubbles[used]
		var panel: Panel = bubble["panel"]
		var head: Vector3 = g.get_head_position() + Vector3(0, 0.3, 0)
		var sp: Vector2 = cam.unproject_position(head)
		panel.position = Vector2(sp.x - 68, sp.y - 96)
		panel.visible = sp.x > -120 and sp.x < 1400 and sp.y > 20 and sp.y < 710
		var name_label: Label = bubble["name"]
		name_label.text = "%s · %s" % [data["guest_name"], data["dish_name"]]
		var fill: ColorRect = bubble["fill"]
		var ratio: float = data["patience"]
		fill.size.x = 168.0 * ratio
		var col: Color = data["color"]
		fill.color = col.lerp(C_RED, 1.0 - ratio)
		var patience: Label = bubble["patience"]
		patience.text = "耐心" if ratio > 0.35 else "快等急了…"
		used += 1
	for i in range(used, bubbles.size()):
		var panel2: Panel = bubbles[i]["panel"]
		panel2.visible = false


func toast(text: String) -> void:
	if toast_label == null:
		return
	var old: Tween = toast_label.get_meta("tw") if toast_label.has_meta("tw") else null
	if old != null and old.is_valid():
		old.kill()
	toast_label.text = text
	toast_label.modulate = Color(1, 1, 1, 1)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(1.8)
	tw.tween_property(toast_label, "modulate:a", 0.0, 0.6)
	toast_label.set_meta("tw", tw)


func flash(color: Color, alpha: float) -> void:
	if flash_rect == null:
		return
	var old: Tween = flash_rect.get_meta("tw") if flash_rect.has_meta("tw") else null
	if old != null and old.is_valid():
		old.kill()
	flash_rect.color = Color(color.r, color.g, color.b, alpha)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(flash_rect, "color:a", 0.0, 0.4)
	flash_rect.set_meta("tw", tw)


func pulse_gold() -> void:
	if gold_label == null:
		return
	var old: Tween = gold_label.get_meta("tw") if gold_label.has_meta("tw") else null
	if old != null and old.is_valid():
		old.kill()
	gold_label.add_theme_color_override("font_color", C_GOLD)
	var tw := create_tween()
	tw.tween_property(gold_label, "modulate", Color(1.0, 0.85, 0.55, 1), 0.1)
	tw.tween_property(gold_label, "modulate", Color(1, 1, 1, 1), 0.35)
	gold_label.set_meta("tw", tw)


func toggle_debug() -> void:
	debug_label.visible = not debug_label.visible


# ---------------------------------------------------------------- 面板状态

func show_title() -> void:
	title_panel.visible = true
	hud.visible = false
	day_end_panel.visible = false
	result_panel.visible = false
	cooking_panel.visible = false
	overlay.color = Color(1.0, 0.98, 0.93)


func hide_title() -> void:
	title_panel.visible = false


func show_hud() -> void:
	hud.visible = true
	tips_panel.visible = true
	tips_timer = 32.0


func hide_hud() -> void:
	hud.visible = false
	hide_prompt()


func show_day_end(day_no: int, income: int, served: int) -> void:
	day_end_panel.visible = true
	hud.visible = false
	var title: Label = day_end_panel.find_child("Title", true, false)
	var body: Label = day_end_panel.find_child("Body", true, false)
	if title != null:
		title.text = "第 %d 天 · 打烊" % day_no
	if body != null:
		body.text = "今日收入 %d 金 · 服务 %d 位客人\n累计金币 %d / %d" % [income, served, sim.gold, InnSim.GOAL_GOLD]
	overlay.color = Color(1.0, 0.9, 0.78)


func hide_day_end() -> void:
	day_end_panel.visible = false


func show_result(p_sim) -> void:
	result_panel.visible = true
	hud.visible = false
	var title: Label = result_panel.find_child("Title", true, false)
	var body: Label = result_panel.find_child("Body", true, false)
	if title != null:
		if p_sim.win:
			title.text = "目标达成 · 旅店站稳了！"
			title.add_theme_color_override("font_color", C_GREEN)
		else:
			title.text = "差一点 · 但故事还长"
			title.add_theme_color_override("font_color", C_RED)
	if body != null:
		body.text = "总金币 %d / %d\n服务客人 %d 位 · 客人流失 %d 位\n健康 %d · 心情 %d\n\n种子 %d" % [
			p_sim.gold, InnSim.GOAL_GOLD, p_sim.served, p_sim.unhappy,
			int(p_sim.health), int(p_sim.mood), p_sim.seed_used,
		]
	overlay.color = Color(0.74, 0.82, 1.0)


func hide_result() -> void:
	result_panel.visible = false


func _process(_dt: float) -> void:
	pass


func _exit_tree() -> void:
	_icon_cache.clear()
	theme = null


# ---------------------------------------------------------------- 内嵌控件

class MeterBadge extends Control:
	var icon: Texture2D
	var value := 100.0
	var color := Color("#d95f5f")
	var font: Font
	var _sb: StyleBoxFlat

	func _draw() -> void:
		if font == null:
			return
		if _sb == null:
			_sb = StyleBoxFlat.new()
			_sb.bg_color = Color(0.165, 0.125, 0.095, 0.92)
			_sb.border_color = Color("#d9a441")
			_sb.set_border_width_all(2)
			_sb.set_corner_radius_all(12)
		var rect := Rect2(0, 0, size.x, size.y)
		draw_style_box(_sb, rect)
		if icon != null:
			draw_texture_rect(icon, Rect2(13, 8, 38, 38), false, Color.WHITE)
		# 环形进度
		draw_arc(Vector2(32, 27), 23.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(value / 100.0, 0.0, 1.0), 28, color, 3.0, true)
		var vt := str(int(round(value)))
		var vs := font.get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		draw_string(font, Vector2(32 - vs.x * 0.5, 58), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f6ecd8"))


class MiniMap extends Control:
	var font: Font
	var player_ref = null

	func _draw() -> void:
		var center := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(center, r, Color("#5b3d27"))
		draw_circle(center, r - 2.5, Color("#d6c5a5"))
		draw_circle(center, r - 5.0, Color("#d6c5a5"))
		draw_circle(center, r - 9.0, Color("#3f8a95"))
		draw_circle(center, r - 22.0, Color("#c8a66d"))
		draw_circle(center, r - 27.0, Color("#8aa347"))
		draw_circle(center, r - 38.0, Color("#97ae52"))
		var scale := (r - 12.0) / 10.0
		_dot(center, Vector2(-2.3, -2.9) * scale, Color("#9c4630"), 5.0)
		_dot(center, Vector2(-3.9, 1.9) * scale, Color("#5f7233"), 4.0)
		_dot(center, Vector2(3.5, -2.3) * scale, Color("#e39a52"), 3.5)
		_dot(center, Vector2(4.45, 0.95) * scale, Color("#d9a441"), 3.5)
		_dot(center, Vector2(1.5, 7.6) * scale, Color("#8fd0e8"), 3.0)
		if player_ref != null and is_instance_valid(player_ref):
			var p: Vector2 = center + Vector2(player_ref.position.x, player_ref.position.z) * scale
			var yaw: float = player_ref.rotation.y
			var dir := Vector2(sin(yaw), cos(yaw))
			var perp := Vector2(-dir.y, dir.x)
			draw_colored_polygon(
				PackedVector2Array([p + dir * 7.0, p - dir * 4.0 + perp * 5.0, p - dir * 4.0 - perp * 5.0]),
				Color("#3c2f20")
			)
			draw_circle(p, 2.6, Color("#f2e3c2"))
		if font != null:
			draw_string(font, center + Vector2(-4, -r + 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.25, 0.18, 0.1, 0.95))

	func _dot(center: Vector2, offset: Vector2, color: Color, radius: float) -> void:
		var p := center + offset
		draw_circle(p, radius, color)
		draw_circle(p, radius * 0.45, color.lightened(0.5))
