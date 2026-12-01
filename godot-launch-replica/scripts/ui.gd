extends CanvasLayer
## 灯湾旅店 · 中文 UI（1280×720 设计稿）：标题 / HUD / 烹饪面板 / 打烊 / 结算。
## 布局与信息层级参考同类经营游戏，视觉与文案原创：暖色纸张 + 木框 + 圆形状态徽章 + 圆形小地图。

signal start_requested
signal restart_requested
signal cook_requested
signal close_cooking_requested
signal next_day_requested

const C_PARCH := Color("#f2e3c2")
const C_PARCH_DARK := Color("#e4cfa4")
const C_WOOD := Color("#7a5230")
const C_WOOD_DARK := Color("#4a3726")
const C_INK := Color("#4a3726")
const C_MUTED := Color("#7a6650")
const C_GOLD := Color("#d9a441")
const C_GREEN := Color("#6f9a4d")
const C_RED := Color("#c8564a")

var main
var sim

var root: Control
var overlay: ColorRect
var flash_rect: ColorRect
var hud: Control
var title_panel: Control
var day_end_panel: Control
var result_panel: Control
var cooking_panel: Control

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


func setup(p_main) -> void:
	main = p_main
	sim = main.sim
	layer = 3
	_build_theme()
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)

	overlay = ColorRect.new()
	overlay.color = Color(1, 1, 1, 1)
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	overlay.material = mul
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)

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


func _build_theme() -> void:
	theme = Theme.new()
	theme.default_font = InnAssets.ui_font()
	theme.default_font_size = 18


func _style(bg: Color, border: Color, radius := 10, border_w := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0.1, 0.07, 0.04, 0.25)
	sb.shadow_size = 6
	return sb


func _panel(bg := C_PARCH, border := C_WOOD, radius := 10) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(bg, border, radius))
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
	b.add_theme_color_override("font_color", C_PARCH)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", C_PARCH_DARK)
	b.add_theme_stylebox_override("normal", _style(C_WOOD, C_WOOD_DARK, 8))
	b.add_theme_stylebox_override("hover", _style(C_WOOD.lightened(0.12), C_WOOD_DARK, 8))
	b.add_theme_stylebox_override("pressed", _style(C_WOOD.darkened(0.15), C_WOOD_DARK, 8))
	b.add_theme_stylebox_override("disabled", _style(Color("#9a8a72"), C_WOOD_DARK, 8))
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	return b


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	# 左上：天数/金币/服务
	var top_left := _panel(C_PARCH, C_WOOD, 12)
	top_left.position = Vector2(18, 16)
	top_left.custom_minimum_size = Vector2(300, 0)
	hud.add_child(top_left)
	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 4)
	top_left.add_child(tl_box)
	day_label = _label("第 1 天 · 08:00", 22, C_INK)
	tl_box.add_child(day_label)
	gold_label = _label("金币 0 / 150", 20, C_WOOD_DARK)
	tl_box.add_child(gold_label)
	gold_bar = ProgressBar.new()
	gold_bar.custom_minimum_size = Vector2(268, 10)
	gold_bar.max_value = 100.0
	gold_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#8f7a55")
	bar_bg.set_corner_radius_all(5)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = C_GOLD
	bar_fill.set_corner_radius_all(5)
	gold_bar.add_theme_stylebox_override("background", bar_bg)
	gold_bar.add_theme_stylebox_override("fill", bar_fill)
	tl_box.add_child(gold_bar)
	served_label = _label("服务 0 位 · 心情 70", 15, C_MUTED)
	tl_box.add_child(served_label)

	# 右上：操作提示
	var top_right := _panel(Color(0.95, 0.89, 0.76, 0.9), C_WOOD, 10)
	top_right.position = Vector2(966, 16)
	top_right.custom_minimum_size = Vector2(296, 0)
	hud.add_child(top_right)
	var tr_box := VBoxContainer.new()
	tr_box.add_theme_constant_override("separation", 2)
	top_right.add_child(tr_box)
	tr_box.add_child(_label("操作提示", 15, C_WOOD_DARK))
	tr_box.add_child(_label("WASD 移动 · Shift 冲刺", 15, C_INK))
	tr_box.add_child(_label("E 互动 · F 吃一份菜", 15, C_INK))
	tr_box.add_child(_label("按住左键瞄准水面，松开射鱼", 15, C_INK))
	tr_box.add_child(_label("客人点单后去灶台烹饪，再上菜", 15, C_INK))

	# 左下：四项状态
	for i in 4:
		var badge := MeterBadge.new()
		badge.font = InnAssets.ui_font()
		badge.custom_minimum_size = Vector2(76, 96)
		badge.position = Vector2(18 + i * 80, 606)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(badge)
		meters.append(badge)
	meters[0].title = "健康"
	meters[0].short = "健"
	meters[0].color = Color("#d95f5f")
	meters[1].title = "饱食"
	meters[1].short = "食"
	meters[1].color = Color("#e0a244")
	meters[2].title = "精力"
	meters[2].short = "力"
	meters[2].color = Color("#6fb8d9")
	meters[3].title = "心情"
	meters[3].short = "心"
	meters[3].color = Color("#b98ad9")

	# 底部：菜品快捷栏
	var bar := _panel(Color(0.23, 0.17, 0.12, 0.88), C_WOOD, 10)
	bar.position = Vector2(392, 618)
	bar.custom_minimum_size = Vector2(496, 0)
	hud.add_child(bar)
	var bar_box := HBoxContainer.new()
	bar_box.add_theme_constant_override("separation", 8)
	bar.add_child(bar_box)
	var dish_meta := [
		["蔬菜汤", "汤", Color("#e39a52")],
		["香草烤鱼", "烤鱼", Color("#5fb6c9")],
		["田园拼盘", "拼盘", Color("#d96b6b")],
	]
	for i in 3:
		var slot := _hotbar_slot(dish_meta[i][0], dish_meta[i][1], dish_meta[i][2])
		bar_box.add_child(slot)
		hotbar_counts.append(slot.get_meta("count_label"))
	var mat_slot := _hotbar_slot("食材袋", "食材", Color("#8fbf5a"))
	bar_box.add_child(mat_slot)
	hotbar_ingredients = mat_slot.get_meta("count_label")

	# 右下：地图
	minimap = MiniMap.new()
	minimap.font = InnAssets.ui_font()
	minimap.position = Vector2(1092, 532)
	minimap.custom_minimum_size = Vector2(170, 170)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(minimap)

	# 交互提示
	prompt_panel = _panel(Color(0.16, 0.12, 0.09, 0.86), C_GOLD, 8)
	prompt_panel.visible = false
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(prompt_panel)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	prompt_panel.add_child(ph)
	prompt_key = _label("E", 16, C_GOLD)
	ph.add_child(prompt_key)
	prompt_label = _label("", 17, C_PARCH)
	ph.add_child(prompt_label)

	# 顶部提示
	toast_label = _label("", 20, C_PARCH)
	toast_label.position = Vector2(240, 92)
	toast_label.size = Vector2(800, 32)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_outline_color", Color(0.16, 0.12, 0.08, 0.9))
	toast_label.add_theme_constant_override("outline_size", 8)
	toast_label.modulate.a = 0.0
	hud.add_child(toast_label)

	debug_label = _label("", 13, Color(0.95, 0.95, 0.85, 0.9))
	debug_label.position = Vector2(18, 540)
	debug_label.visible = false
	hud.add_child(debug_label)


func _hotbar_slot(title: String, short: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(112, 58)
	p.add_theme_stylebox_override("panel", _style(Color(0.33, 0.25, 0.18, 0.95), C_WOOD, 7, 1))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	p.add_child(box)
	var strip := ColorRect.new()
	strip.color = color
	strip.custom_minimum_size = Vector2(0, 5)
	box.add_child(strip)
	box.add_child(_label(short, 14, C_PARCH))
	var count := _label("×0", 20, Color.WHITE)
	box.add_child(count)
	p.set_meta("count_label", count)
	return p


func _build_bubbles() -> void:
	for i in 3:
		var b := Panel.new()
		b.custom_minimum_size = Vector2(172, 56)
		b.size = Vector2(172, 56)
		b.add_theme_stylebox_override("panel", _style(Color(0.98, 0.94, 0.84, 0.96), C_WOOD, 8, 2))
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.visible = false
		hud.add_child(b)
		var name_label := _label("", 14, C_INK)
		name_label.position = Vector2(8, 3)
		name_label.size = Vector2(156, 20)
		b.add_child(name_label)
		var bg := ColorRect.new()
		bg.color = Color(0.72, 0.64, 0.5, 0.9)
		bg.position = Vector2(8, 30)
		bg.size = Vector2(156, 9)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bg)
		var fill := ColorRect.new()
		fill.color = C_GREEN
		fill.position = Vector2(8, 30)
		fill.size = Vector2(156, 9)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(fill)
		var patience := _label("", 11, C_MUTED)
		patience.position = Vector2(8, 40)
		patience.size = Vector2(156, 14)
		b.add_child(patience)
		bubbles.append({"panel": b, "name": name_label, "fill": fill, "patience": patience})


# ---------------------------------------------------------------- 标题 / 打烊 / 结算

func _build_title() -> void:
	title_panel = Control.new()
	title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_panel)
	var card := _panel(C_PARCH, C_WOOD, 14)
	card.position = Vector2(64, 100)
	card.custom_minimum_size = Vector2(478, 500)
	title_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(_label("灯湾旅店", 54, C_WOOD_DARK))
	box.add_child(_label("Lantern Bay Inn · 轻度生存 × 旅店经营", 16, C_MUTED))
	var sep := HSeparator.new()
	box.add_child(sep)
	var desc := _label("你和合伙人守着一间湖边旅店。\n白天种菜、采香草、湖边射鱼，在灶台做饭；\n客人入座点单后上菜、结账、擦干净桌子。\n两天内赚够 150 金，也别忘了吃饭和休息。", 16, C_INK)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(440, 0)
	box.add_child(desc)
	box.add_child(_label("WASD 移动 · E 互动 · 左键射鱼 · F 进食", 14, C_MUTED))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	box.add_child(spacer)
	var start := _button("开始营业（Enter）", 20)
	start.custom_minimum_size = Vector2(0, 46)
	start.pressed.connect(func() -> void: start_requested.emit())
	box.add_child(start)
	box.add_child(_label("原创致敬实现 · 参考视频只做机制拆解，资产/文案/UI 均为原创或 CC0", 12, C_MUTED))


func _build_day_end() -> void:
	day_end_panel = Control.new()
	day_end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	day_end_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(day_end_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.06, 0.05, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	day_end_panel.add_child(dim)
	var card := _panel(C_PARCH, C_WOOD, 14)
	card.position = Vector2(392, 190)
	card.custom_minimum_size = Vector2(496, 300)
	day_end_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	var title := _label("第 1 天 · 打烊", 36, C_WOOD_DARK)
	title.name = "Title"
	box.add_child(title)
	var body := _label("", 20, C_INK)
	body.name = "Body"
	box.add_child(body)
	var hint := _label("按 Enter 开始第 2 天", 16, C_MUTED)
	box.add_child(hint)
	var go := _button("继续营业（Enter）", 19)
	go.custom_minimum_size = Vector2(0, 44)
	go.pressed.connect(func() -> void: next_day_requested.emit())
	box.add_child(go)


func _build_result() -> void:
	result_panel = Control.new()
	result_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(result_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.08, 0.12, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_panel.add_child(dim)
	var card := _panel(C_PARCH, C_WOOD, 14)
	card.position = Vector2(352, 158)
	card.custom_minimum_size = Vector2(576, 372)
	result_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	var title := _label("营业结算", 44, C_WOOD_DARK)
	title.name = "Title"
	box.add_child(title)
	var body := _label("", 19, C_INK)
	body.name = "Body"
	box.add_child(body)
	var hint := _label("按 R 再来一局", 16, C_MUTED)
	box.add_child(hint)
	var again := _button("再开一天（R）", 20)
	again.custom_minimum_size = Vector2(0, 46)
	again.pressed.connect(func() -> void: restart_requested.emit())
	box.add_child(again)


# ---------------------------------------------------------------- 烹饪面板

func _build_cooking() -> void:
	cooking_panel = Control.new()
	cooking_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	cooking_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(cooking_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.06, 0.04, 0.42)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cooking_panel.add_child(dim)
	var card := _panel(C_PARCH, C_WOOD, 14)
	card.position = Vector2(184, 96)
	card.custom_minimum_size = Vector2(912, 528)
	cooking_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	box.add_child(head)
	head.add_child(_label("生火做饭", 30, C_WOOD_DARK))
	var sub := _label("挑一个菜谱，凑齐食材就能出锅。做好的菜会放进托盘，最多 4 份。", 15, C_MUTED)
	head.add_child(sub)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	cols.custom_minimum_size = Vector2(0, 360)
	box.add_child(cols)

	var recipe_col := VBoxContainer.new()
	recipe_col.custom_minimum_size = Vector2(300, 0)
	recipe_col.add_theme_constant_override("separation", 6)
	cols.add_child(recipe_col)
	recipe_col.add_child(_label("菜谱（1 / 2 / 3 选择）", 16, C_WOOD_DARK))
	for i in InnSim.DISH_ORDER.size():
		var id: String = InnSim.DISH_ORDER[i]
		var b := _button("", 16)
		b.custom_minimum_size = Vector2(300, 76)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void: select_recipe(i))
		recipe_col.add_child(b)
		recipe_buttons.append(b)

	var ing_col := VBoxContainer.new()
	ing_col.custom_minimum_size = Vector2(300, 0)
	ing_col.add_theme_constant_override("separation", 4)
	cols.add_child(ing_col)
	ing_col.add_child(_label("食材", 16, C_WOOD_DARK))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 4)
	ing_col.add_child(grid)
	for id in InnSim.INGREDIENT_NAMES:
		grid.add_child(_label(InnSim.INGREDIENT_NAMES[id], 17, C_INK))
		var cnt := _label("0", 17, C_WOOD_DARK)
		grid.add_child(cnt)
		ingredient_labels[id] = cnt
	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 10)
	ing_col.add_child(spacer2)
	carry_label = _label("托盘 0 / 4", 15, C_MUTED)
	ing_col.add_child(carry_label)

	var info_col := VBoxContainer.new()
	info_col.custom_minimum_size = Vector2(250, 0)
	info_col.add_theme_constant_override("separation", 6)
	cols.add_child(info_col)
	info_col.add_child(_label("说明", 16, C_WOOD_DARK))
	info_label = _label("", 16, C_INK)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size = Vector2(240, 160)
	info_col.add_child(info_label)
	info_col.add_child(_label("小提示：客人点单后先看需求，\n缺什么就去种/采/钓/收。", 14, C_MUTED))

	cook_progress_bar = ProgressBar.new()
	cook_progress_bar.custom_minimum_size = Vector2(0, 14)
	cook_progress_bar.show_percentage = false
	cook_progress_bar.visible = false
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color("#cbb58d")
	pb_bg.set_corner_radius_all(7)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = C_GOLD
	pb_fill.set_corner_radius_all(7)
	cook_progress_bar.add_theme_stylebox_override("background", pb_bg)
	cook_progress_bar.add_theme_stylebox_override("fill", pb_fill)
	box.add_child(cook_progress_bar)
	cook_progress_label = _label("烹饪中…", 14, C_MUTED)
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
	var close_b := _button("关闭", 17)
	close_b.custom_minimum_size = Vector2(120, 42)
	close_b.pressed.connect(func() -> void: close_cooking_requested.emit())
	foot.add_child(close_b)
	cook_button = _button("烹饪", 17)
	cook_button.custom_minimum_size = Vector2(150, 42)
	cook_button.pressed.connect(func() -> void: cook_requested.emit())
	foot.add_child(cook_button)

	select_recipe(0)


func open_cooking() -> void:
	cooking_panel.visible = true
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
		var col := C_GREEN if active else C_WOOD
		b.add_theme_stylebox_override("normal", _style(col, C_WOOD_DARK, 8))
		b.add_theme_stylebox_override("hover", _style(col.lightened(0.12), C_WOOD_DARK, 8))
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
	var night := 0.0
	if p_sim.day >= 2:
		night = smoothstep(0.5, 0.9, p_sim.day_t())
	var dusk := smoothstep(0.62, 1.0, p_sim.day_t()) * (0.55 if p_sim.day <= 1 else 0.3)
	var day_col := Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.84, 0.66), dusk * 0.5)
	overlay.color = day_col.lerp(Color(0.55, 0.68, 1.0), night)


func set_prompt(text: String, screen_pos: Vector2, available: bool) -> void:
	if cooking_panel.visible or text == "":
		hide_prompt()
		return
	prompt_key.text = "E" if available else "·"
	prompt_key.add_theme_color_override("font_color", C_GOLD if available else Color(0.7, 0.65, 0.55))
	prompt_label.text = text
	prompt_label.add_theme_color_override("font_color", C_PARCH if available else Color(0.78, 0.72, 0.6))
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
		var head: Vector3 = g.get_head_position() + Vector3(0, 0.35, 0)
		var sp: Vector2 = cam.unproject_position(head)
		panel.position = Vector2(sp.x - 60, sp.y - 88)
		panel.visible = sp.x > -100 and sp.x < 1380 and sp.y > 20 and sp.y < 700
		var name_label: Label = bubble["name"]
		name_label.text = "%s · %s" % [data["guest_name"], data["dish_name"]]
		var fill: ColorRect = bubble["fill"]
		var ratio: float = data["patience"]
		fill.size.x = 156.0 * ratio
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
	overlay.color = Color(1.0, 0.97, 0.9)


func hide_title() -> void:
	title_panel.visible = false


func show_hud() -> void:
	hud.visible = true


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
	overlay.color = Color(1.0, 0.86, 0.72)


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
	overlay.color = Color(0.6, 0.72, 1.0)


func hide_result() -> void:
	result_panel.visible = false


func _process(_dt: float) -> void:
	pass


# ---------------------------------------------------------------- 内嵌控件

class MeterBadge extends Control:
	var title := "健康"
	var short := "健"
	var value := 100.0
	var color := Color("#d95f5f")
	var font: Font

	func _draw() -> void:
		if font == null:
			return
		var c := Vector2(size.x * 0.5, 32.0)
		draw_circle(c, 25.0, Color(0.16, 0.12, 0.09, 0.8))
		draw_arc(c, 29.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(value / 100.0, 0.0, 1.0), 36, color, 5.0, true)
		draw_circle(c, 21.0, color.darkened(0.46))
		var s := font.get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		draw_string(font, Vector2(c.x - s.x * 0.5, c.y + 6), short, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#f6ecd8"))
		var vt := str(int(round(value)))
		var vs := font.get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		draw_string(font, Vector2(c.x - vs.x * 0.5, c.y + 19), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.85))
		var ts := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		draw_string(font, Vector2(size.x * 0.5 - ts.x * 0.5, size.y - 4.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.97, 0.92, 0.82, 0.9))


class MiniMap extends Control:
	var font: Font
	var player_ref = null

	func _draw() -> void:
		var center := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(center, r, Color("#8a6a44"))
		draw_circle(center, r - 2.0, Color("#e6c986"))
		draw_circle(center, r - 5.0, Color(0.47, 0.75, 0.82, 1.0))
		draw_circle(center, r - 22.0, Color("#d8b878"))
		draw_circle(center, r - 28.0, Color("#86b45a"))
		draw_circle(center, r - 40.0, Color("#93bf62"))
		var scale := (r - 12.0) / 10.0
		_dot(center, Vector2(-2.3, -2.9) * scale, Color("#a8442f"), 5.0)
		_dot(center, Vector2(-3.9, 1.9) * scale, Color("#5c8a3a"), 4.0)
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
			draw_string(font, center + Vector2(-4, -r + 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.3, 0.22, 0.12, 0.9))

	func _dot(center: Vector2, offset: Vector2, color: Color, radius: float) -> void:
		var p := center + offset
		draw_circle(p, radius, color)
		draw_circle(p, radius * 0.45, color.lightened(0.45))
