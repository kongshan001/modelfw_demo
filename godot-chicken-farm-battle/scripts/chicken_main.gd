extends Node2D

## 咯咯农场 · 主控 / 视图 / UI
## - 逻辑在 ChickenSim（RefCounted）；本脚本只负责输入、程序化渲染、HUD 与结算。
## - 战斗单位用 2 个 MultiMesh（鸡/魔物）+ 程序化图集；首领单独 Sprite2D。
## - 全部美术由 ChickenArt 在启动时生成，无外部贴图/模型。

const D = preload("res://scripts/chicken_data.gd")
const ART = preload("res://scripts/chicken_art.gd")

const C_PANEL := Color(0.11, 0.15, 0.09, 0.94)
const C_PANEL2 := Color(0.16, 0.22, 0.12, 0.96)
const C_CARD := Color(0.14, 0.19, 0.11, 0.96)
const C_CARD_HI := Color(0.20, 0.27, 0.15, 0.98)
const C_TEXT := Color("#f6efdd")
const C_DIM := Color("#bcc8a8")
const C_MUTED := Color("#8b9a7c")
const C_GREEN := Color("#93d45f")
const C_GOLD := Color("#f3c453")
const C_ORANGE := Color("#ee8c3c")
const C_RED := Color("#e05a4e")
const C_TEAL := Color("#5fcbb3")
const C_BLUE := Color("#85b9e8")
const C_PURPLE := Color("#c09cea")
const C_OUTLINE := Color("#241a12")

const CARD_W := 244.0
const CARD_H := 120.0
const CHIP_W := 200.0

var sim: ChickenSim
var chicken_atlas: ImageTexture
var monster_atlas: ImageTexture
var boss_texture: ImageTexture
var icon_texture: ImageTexture
var farm_bg_texture: ImageTexture
var battle_bg_texture: ImageTexture

var font_regular: SystemFont
var font_bold: SystemFont

var farm_world: Node2D
var battle_world: Node2D
var farm_bg: Sprite2D
var battle_bg: Sprite2D
var farm_chicks: Array[Dictionary] = []

var chicken_mm: MultiMeshInstance2D
var monster_mm: MultiMeshInstance2D
var boss_sprite: Sprite2D
var overlay: Node2D
var float_layer: Node2D

var ui_layer: CanvasLayer
var ui_root: Control
var farm_root: Control
var battle_root: Control
var modal_layer: Control

var farm_grain_label: Label
var farm_roster_label: Label
var farm_deployed_label: Label
var farm_stage_label: Label
var roster_grid: Control
var deploy_list: Control
var synergy_box: Control
var hatch_button: Button
var hatch_sub: Label
var start_button: Button
var start_sub: Label
var formation_buttons: Array[Button] = []
var formation_desc: Label
var farm_chick_hint: Label

var battle_coop_fill: ColorRect
var battle_coop_text: Label
var battle_wave_label: Label
var battle_wave_sub: Label
var battle_pips: Array[ColorRect] = []
var battle_earned_label: Label
var battle_kill_label: Label
var battle_pause_button: Button
var battle_speed_button: Button
var squad_bar: Control
var squad_chips: Array[Dictionary] = []
var boss_panel: Panel
var boss_fill: ColorRect
var boss_name: Label

var toast_bg: Panel
var toast_label: Label
var toast_t: float = 0.0
var banner_label: Label
var banner_t: float = 0.0
var help_overlay: Control
var pause_overlay: Control
var result_overlay: Control
var result_content: Control
var help_body: Label
var pause_stats: Label

var floaters: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var shake_t: float = 0.0
var shake_mag: float = 0.0
var hitstop_t: float = 0.0
var coop_flash_t: float = 0.0
var capture_mode: bool = false
var view_rng := RandomNumberGenerator.new()
var farm_time: float = 0.0
var hud_tick: float = 0.0
var last_result_win: bool = false


func _ready() -> void:
	view_rng.seed = 24680
	sim = ChickenSim.new(20261201)
	_build_art()
	_build_world()
	_build_ui()
	_show_farm()


func _process(delta: float) -> void:
	if capture_mode:
		return
	_tick_frame(delta, true)


func _tick_frame(delta: float, tick_sim: bool) -> void:
	if sim.phase == ChickenSim.PHASE_BATTLE and tick_sim and not sim.paused and hitstop_t <= 0.0:
		sim.tick(delta)
	_consume_events()
	hitstop_t = maxf(0.0, hitstop_t - delta)
	coop_flash_t = maxf(0.0, coop_flash_t - delta)
	_tick_visual(delta)
	if sim.phase == ChickenSim.PHASE_BATTLE or sim.phase == ChickenSim.PHASE_RESULT:
		_sync_battle_view()
		_refresh_battle_hud(delta)
	else:
		_tick_farm(delta)
	_update_toast(delta)
	_update_banner(delta)


# ————————————————————————————————— 资源 —————————————————————————————————

func _build_art() -> void:
	chicken_atlas = ART.build_chicken_atlas()
	monster_atlas = ART.build_monster_atlas()
	boss_texture = ART.build_boss_sheet()
	icon_texture = ART.build_icons()
	farm_bg_texture = ART.build_farm_bg()
	battle_bg_texture = ART.build_battle_bg()
	font_regular = SystemFont.new()
	font_regular.font_names = PackedStringArray([
		"PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Microsoft YaHei",
		"WenQuanYi Micro Hei", "Noto Sans SC"
	])
	font_regular.font_weight = 400
	font_regular.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font_bold = SystemFont.new()
	font_bold.font_names = font_regular.font_names
	font_bold.font_weight = 700
	font_bold.antialiasing = TextServer.FONT_ANTIALIASING_GRAY


func _build_world() -> void:
	farm_world = Node2D.new()
	farm_world.name = "FarmWorld"
	add_child(farm_world)
	farm_bg = Sprite2D.new()
	farm_bg.texture = farm_bg_texture
	farm_bg.centered = false
	farm_bg.z_index = -10
	farm_world.add_child(farm_bg)
	for i in 7:
		var sp := Sprite2D.new()
		sp.centered = true
		sp.z_index = 1
		farm_world.add_child(sp)
		farm_chicks.append({
			"sprite": sp, "home": Vector2(70 + i * 38, 470 + (i % 3) * 36),
			"pos": Vector2(70 + i * 38, 470 + (i % 3) * 36),
			"target": Vector2(70 + i * 38, 470 + (i % 3) * 36),
			"phase": view_rng.randf() * 6.0, "dir": 1.0, "pause": view_rng.randf() * 2.0
		})

	battle_world = Node2D.new()
	battle_world.name = "BattleWorld"
	add_child(battle_world)
	battle_world.visible = false
	battle_bg = Sprite2D.new()
	battle_bg.texture = battle_bg_texture
	battle_bg.centered = false
	battle_bg.z_index = -10
	battle_world.add_child(battle_bg)

	chicken_mm = _make_multimesh(chicken_atlas, D.CHICKEN_MAX, 4, 5)
	battle_world.add_child(chicken_mm)
	monster_mm = _make_multimesh(monster_atlas, D.MONSTER_MAX, 4, 3)
	battle_world.add_child(monster_mm)

	boss_sprite = Sprite2D.new()
	boss_sprite.texture = boss_texture
	boss_sprite.hframes = 4
	boss_sprite.vframes = 1
	boss_sprite.frame = 0
	boss_sprite.scale = Vector2(0.88, 0.88)
	boss_sprite.flip_h = true
	boss_sprite.z_index = 2
	boss_sprite.visible = false
	battle_world.add_child(boss_sprite)

	overlay = Node2D.new()
	overlay.z_index = 5
	battle_world.add_child(overlay)
	overlay.draw.connect(_draw_overlay)

	float_layer = Node2D.new()
	float_layer.z_index = 9
	battle_world.add_child(float_layer)
	for i in 28:
		var l := Label.new()
		l.size = Vector2(180, 26)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_font_override("font", font_bold)
		l.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.03, 0.95))
		l.add_theme_constant_override("outline_size", 5)
		l.visible = false
		float_layer.add_child(l)
		floaters.append({"label": l, "t": 0.0, "dur": 0.0, "vy": 0.0})


func _make_multimesh(atlas: Texture2D, count: int, cols: int, rows: int) -> MultiMeshInstance2D:
	var mmi := MultiMeshInstance2D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = count
	mmi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/unit_atlas.gdshader")
	mat.set_shader_parameter("atlas", atlas)
	mat.set_shader_parameter("cols", cols)
	mat.set_shader_parameter("rows", rows)
	mmi.material = mat
	for i in count:
		mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2.ZERO, 0.0, Vector2(-100, -100)))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	return mmi


# ————————————————————————————————— UI 基础 —————————————————————————————————

func _sb(bg: Color, border: Color = Color.TRANSPARENT, bw: int = 0, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.border_color = border
	sb.content_margin_left = 0.0
	sb.content_margin_right = 0.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	return sb


func _panel(parent: Node, rect: Rect2, bg: Color, radius: int = 10,
		border: Color = Color.TRANSPARENT, bw: int = 0) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", _sb(bg, border, bw, radius))
	parent.add_child(p)
	return p


func _label(parent: Node, pos: Vector2, size: Vector2, text: String, fsize: int,
		col: Color = C_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, bold: bool = false) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", font_bold if bold else font_regular)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	parent.add_child(l)
	return l


func _button(parent: Node, rect: Rect2, text: String, fsize: int, cb: Callable,
		bg: Color = C_PANEL2, fg: Color = C_TEXT, bold: bool = false) -> Button:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_font_override("font", font_bold if bold else font_regular)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(fg.r, fg.g, fg.b, 0.38))
	b.add_theme_stylebox_override("normal", _sb(bg, bg.lightened(0.16), 1, 8))
	b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.10), bg.lightened(0.30), 1, 8))
	b.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.12), bg.lightened(0.10), 1, 8))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.20, 0.22, 0.18, 0.75),
		Color(0.30, 0.32, 0.27, 0.7), 1, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _icon(parent: Node, pos: Vector2, size_px: Vector2, index: int) -> TextureRect:
	var at := AtlasTexture.new()
	at.atlas = icon_texture
	at.region = Rect2(index * ART.ICON, 0, ART.ICON, ART.ICON)
	var tr := TextureRect.new()
	tr.texture = at
	tr.position = pos
	tr.size = size_px
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


func _chicken_tex(type_idx: int, frame: int = 0) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = chicken_atlas
	at.region = Rect2(frame * ART.CHICKEN_CELL, type_idx * ART.CHICKEN_CELL,
		ART.CHICKEN_CELL, ART.CHICKEN_CELL)
	return at


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = font_regular
	theme.default_font_size = 14
	ui_root.theme = theme
	ui_layer.add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	farm_root = Control.new()
	farm_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(farm_root)
	farm_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_farm_ui()

	battle_root = Control.new()
	battle_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_root.visible = false
	ui_root.add_child(battle_root)
	battle_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_battle_ui()

	toast_bg = _panel(ui_root, Rect2(430, 16, 420, 42), Color(0.07, 0.10, 0.05, 0.94), 10,
		Color(0.42, 0.52, 0.32, 0.65), 1)
	toast_bg.visible = false
	toast_label = _label(ui_root, Vector2(438, 19), Vector2(404, 36), "", 15, C_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	toast_label.add_theme_color_override("font_outline_color", C_OUTLINE)
	toast_label.add_theme_constant_override("outline_size", 5)
	toast_label.visible = false

	modal_layer = Control.new()
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(modal_layer)
	modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_help_overlay()
	_build_pause_overlay()
	_build_result_overlay()


# ————————————————————————————————— 农场 UI —————————————————————————————————

func _build_farm_ui() -> void:
	var top := _panel(farm_root, Rect2(16, 12, 1248, 58), C_PANEL, 12)
	_label(top, Vector2(18, 8), Vector2(320, 40), "咯咯农场 · 鸡群出征", 22, C_TEXT,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	_label(top, Vector2(320, 10), Vector2(300, 36), "养一窝鸡，守一座农场", 12, C_DIM)
	_icon(top, Vector2(722, 14), Vector2(30, 30), 0)
	farm_grain_label = _label(top, Vector2(756, 10), Vector2(150, 38), "谷粒 60", 19, C_GOLD,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	farm_roster_label = _label(top, Vector2(916, 10), Vector2(160, 38), "鸡窝 4/8", 14, C_DIM)
	farm_deployed_label = _label(top, Vector2(1072, 10), Vector2(120, 38), "上阵 4/6", 14, C_DIM)
	var help_btn := _button(top, Rect2(1196, 13, 36, 32), "?", 17,
		func() -> void: _toggle_help(), C_PANEL2, C_TEXT, true)
	help_btn.tooltip_text = "玩法说明（H）"

	var coop_header := _panel(farm_root, Rect2(16, 84, 340, 54), Color(0.10, 0.14, 0.08, 0.82), 12)
	_label(coop_header, Vector2(14, 6), Vector2(300, 24), "鸡舍 · 咕咕农场", 17, C_TEXT,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	farm_stage_label = _label(coop_header, Vector2(14, 28), Vector2(310, 18),
		"第 1 关 · 魔物从右边林子来", 11, C_DIM)

	var hint_panel := _panel(farm_root, Rect2(16, 566, 340, 34), Color(0.10, 0.14, 0.08, 0.72), 10)
	farm_chick_hint = _label(hint_panel, Vector2(6, 2), Vector2(328, 30),
		"鸡在院子里晒太阳，等你带它们出门", 11, C_DIM, HORIZONTAL_ALIGNMENT_CENTER)

	roster_grid = Control.new()
	roster_grid.position = Vector2(372, 84)
	roster_grid.size = Vector2(500, 520)
	roster_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	farm_root.add_child(roster_grid)

	var deploy_panel := _panel(farm_root, Rect2(884, 84, 380, 520), C_PANEL, 12)
	_label(deploy_panel, Vector2(16, 8), Vector2(250, 24), "出战鸡群", 17, C_TEXT,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	_label(deploy_panel, Vector2(270, 10), Vector2(100, 20), "最多 6 窝", 10, C_MUTED,
		HORIZONTAL_ALIGNMENT_RIGHT)
	deploy_list = Control.new()
	deploy_list.position = Vector2(10, 38)
	deploy_list.size = Vector2(360, 396)
	deploy_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deploy_panel.add_child(deploy_list)
	_label(deploy_panel, Vector2(16, 442), Vector2(120, 20), "羁绊", 13, C_GOLD,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	synergy_box = Control.new()
	synergy_box.position = Vector2(16, 464)
	synergy_box.size = Vector2(348, 46)
	synergy_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deploy_panel.add_child(synergy_box)

	hatch_button = _button(farm_root, Rect2(16, 612, 340, 58), "孵化一窝", 19,
		func() -> void: _on_hatch(), C_ORANGE, Color(0.16, 0.08, 0.02), true)
	hatch_sub = _label(farm_root, Vector2(16, 674), Vector2(340, 28),
		"消耗 14 谷 · 随机 5 种鸡 · 每窝 4 只", 11, C_DIM, HORIZONTAL_ALIGNMENT_CENTER)

	var formation_panel := _panel(farm_root, Rect2(372, 612, 512, 92), C_PANEL, 12)
	_label(formation_panel, Vector2(10, 4), Vector2(90, 18), "阵型", 12, C_DIM)
	for i in 3:
		var fi := i
		var b := _button(formation_panel, Rect2(8 + i * 166, 22, 156, 34),
			String(D.FORMATIONS[i]["name"]), 13,
			func() -> void: _on_formation(fi), C_PANEL2, C_TEXT)
		formation_buttons.append(b)
	formation_desc = _label(formation_panel, Vector2(8, 60), Vector2(496, 26), "", 11, C_DIM)

	start_button = _button(farm_root, Rect2(884, 612, 380, 76), "出发！", 30,
		func() -> void: _on_start_battle(), C_GREEN, Color(0.13, 0.08, 0.02), true)
	start_sub = _label(farm_root, Vector2(884, 690), Vector2(380, 22), "", 11, C_DIM,
		HORIZONTAL_ALIGNMENT_CENTER)


func _rebuild_farm_ui() -> void:
	for c in roster_grid.get_children():
		c.visible = false
		c.queue_free()
	for c in deploy_list.get_children():
		c.visible = false
		c.queue_free()
	for c in synergy_box.get_children():
		c.visible = false
		c.queue_free()
	var slot := 0
	for i in D.ROSTER_MAX:
		var col := i % 2
		var row := i / 2
		var rect := Rect2(col * 256.0, row * 130.0, CARD_W, CARD_H)
		if i < sim.roster.size():
			_build_nest_card(roster_grid, rect, sim.roster[i], slot)
		else:
			_build_empty_card(roster_grid, rect)
		slot += 1
	for i in D.DEPLOY_MAX:
		_build_deploy_row(deploy_list, i)
	var syn := sim.synergy_status()
	for i in syn.size():
		var s: Dictionary = syn[i]
		var active := bool(s["active"])
		var col := C_GREEN if active else C_MUTED
		var mark := "●" if active else "○"
		_label(synergy_box, Vector2(0, i * 12), Vector2(348, 12),
			"%s %s：%s" % [mark, String(s["name"]), String(s["desc"])], 10, col)
	_refresh_farm_labels()
	_refresh_formation_buttons()
	_refresh_farm_chicks()


func _build_nest_card(parent: Node, rect: Rect2, nest: Dictionary, _slot: int) -> void:
	var uid := int(nest["uid"])
	var deployed := sim.is_deployed(uid)
	var type_idx := int(nest["type_idx"])
	var t: Dictionary = D.TYPES[type_idx]
	var tr: Dictionary = D.trait_by_id(String(nest["trait"]))
	var level := int(nest["level"])
	var card := _panel(parent, rect, C_CARD_HI if deployed else C_CARD, 10,
		C_GREEN if deployed else Color(0.30, 0.36, 0.24, 0.8), 2 if deployed else 1)
	var accent := Color(String(t["accent"]))
	_rect_strip(card, 4, 6, 4, CARD_H - 12, accent)
	var portrait_bg := Panel.new()
	portrait_bg.position = Vector2(10, 8)
	portrait_bg.size = Vector2(56, 56)
	var pbg := _sb(Color(accent.r, accent.g, accent.b, 0.28), Color(accent.r, accent.g, accent.b, 0.6), 1, 12)
	portrait_bg.add_theme_stylebox_override("panel", pbg)
	portrait_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(portrait_bg)
	var portrait := TextureRect.new()
	portrait.texture = _chicken_tex(type_idx)
	portrait.position = Vector2(12, 10)
	portrait.size = Vector2(52, 52)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(portrait)
	_label(card, Vector2(68, 4), Vector2(170, 22), sim.nest_display_name(nest), 15, C_TEXT,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	_label(card, Vector2(68, 25), Vector2(80, 18), "Lv.%d" % level, 12, C_GOLD)
	_label(card, Vector2(112, 25), Vector2(126, 18), "词条·%s" % String(tr["name"]), 11, C_PURPLE)
	var stats := _nest_display_stats(nest)
	_label(card, Vector2(12, 61), Vector2(224, 15),
		"生命 %d   攻击 %d   射程 %d" % [int(stats["hp"]), int(stats["atk"]), int(stats["range"])],
		10, C_DIM)
	_label(card, Vector2(12, 76), Vector2(224, 14), String(tr["desc"]), 9, C_MUTED)
	if deployed:
		var badge := _panel(card, Rect2(184, 6, 50, 20), Color(0.24, 0.38, 0.16, 0.95), 6, C_GREEN, 1)
		_label(badge, Vector2(0, 0), Vector2(50, 20), "已上阵", 9, C_GREEN,
			HORIZONTAL_ALIGNMENT_CENTER, true)
	var deploy_text := "下阵" if deployed else "上阵"
	var db := _button(card, Rect2(12, 92, 64, 23), deploy_text, 11,
		func() -> void: _on_deploy_toggle(uid), C_PANEL2, C_TEXT)
	var cost := D.feed_cost(level)
	var can_feed := level < D.LEVEL_MAX and sim.grain >= cost
	var fb := _button(card, Rect2(80, 92, 78, 23),
		"喂食 %d" % cost if level < D.LEVEL_MAX else "已满级", 11,
		func() -> void: _on_feed(uid), C_PANEL2, C_TEXT)
	fb.disabled = not can_feed
	if not can_feed:
		fb.tooltip_text = "谷粒不够" if level < D.LEVEL_MAX else "已经满级"
	var sb := _button(card, Rect2(162, 92, 70, 23), "卖出 %d" % D.sell_value(level), 11,
		func() -> void: _on_sell(uid), Color(0.30, 0.18, 0.14, 0.95), C_TEXT)
	if deployed:
		db.tooltip_text = "撤回名册"


func _rect_strip(parent: Control, x: float, y: float, w: float, h: float, col: Color) -> void:
	var r := ColorRect.new()
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)


func _build_empty_card(parent: Node, rect: Rect2) -> void:
	var card := _panel(parent, rect, Color(0.12, 0.16, 0.10, 0.78), 10,
		Color(0.32, 0.36, 0.27, 0.55), 1)
	_label(card, Vector2(12, 24), Vector2(220, 26), "空鸡窝", 17, C_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	_label(card, Vector2(12, 50), Vector2(220, 20), "孵一窝新鸡，试试新词条", 10, C_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER)
	var b := _button(card, Rect2(62, 78, 120, 28), "孵化 14 谷", 12,
		func() -> void: _on_hatch(), C_PANEL2, C_TEXT)
	b.disabled = sim.grain < D.HATCH_COST


func _build_deploy_row(parent: Node, i: int) -> void:
	var rect := Rect2(0, i * 64, 360, 58)
	if i < sim.deployed_uids.size():
		var uid: int = sim.deployed_uids[i]
		var nest := sim.roster_entry(uid)
		if nest.is_empty():
			return
		var type_idx := int(nest["type_idx"])
		var tr: Dictionary = D.trait_by_id(String(nest["trait"]))
		var p := _panel(parent, rect, C_CARD, 9, Color(0.38, 0.46, 0.30, 0.7), 1)
		var icon := TextureRect.new()
		icon.texture = _chicken_tex(type_idx)
		icon.position = Vector2(6, 8)
		icon.size = Vector2(40, 40)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(icon)
		_label(p, Vector2(52, 4), Vector2(200, 22),
			"%s · 4 只" % sim.nest_display_name(nest), 13, C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
		_label(p, Vector2(52, 26), Vector2(220, 20),
			"Lv.%d · %s · %s" % [int(nest["level"]), String(tr["name"]), String(tr["desc"])],
			9, C_DIM)
		_button(p, Rect2(296, 14, 56, 30), "撤下", 11,
			func() -> void: _on_undeploy(uid), C_PANEL2, C_TEXT)
	else:
		var p := _panel(parent, rect, Color(0.10, 0.13, 0.08, 0.55), 9,
			Color(0.28, 0.32, 0.24, 0.5), 1)
		_label(p, Vector2(14, 6), Vector2(300, 22), "空缺", 12, C_MUTED)
		_label(p, Vector2(14, 28), Vector2(300, 18), "从左边名册点『上阵』", 9, C_MUTED)


func _refresh_farm_labels() -> void:
	if farm_grain_label == null:
		return
	farm_grain_label.text = "谷粒 %d" % sim.grain
	farm_roster_label.text = "鸡窝 %d/%d" % [sim.roster.size(), D.ROSTER_MAX]
	farm_deployed_label.text = "上阵 %d/%d" % [sim.deployed_uids.size(), D.DEPLOY_MAX]
	farm_stage_label.text = "第 1 关 · 魔物从右边林子来" if sim.phase == ChickenSim.PHASE_FARM \
		else "战斗中"
	var chickens := sim.deployed_uids.size() * D.SQUAD_SIZE
	start_sub.text = "已上阵 %d 窝 · %d 只鸡" % [sim.deployed_uids.size(), chickens]
	start_button.disabled = sim.deployed_uids.is_empty()
	if sim.deployed_uids.is_empty():
		start_button.tooltip_text = "先上阵至少一窝鸡"
	hatch_button.text = "孵化一窝（%d 谷）" % D.HATCH_COST
	hatch_button.disabled = sim.grain < D.HATCH_COST or sim.roster.size() >= D.ROSTER_MAX
	if sim.roster.size() >= D.ROSTER_MAX:
		hatch_button.tooltip_text = "鸡窝满了，先卖一只"
		hatch_sub.text = "鸡窝满了 · 先卖一只，或喂食升级"
	elif sim.grain < D.HATCH_COST:
		hatch_button.tooltip_text = "谷粒不够"
		hatch_sub.text = "谷粒不够 · 去打赢一波再来"
	else:
		hatch_button.tooltip_text = "得到一窝 4 只鸡 + 随机词条"
		hatch_sub.text = "消耗 14 谷 · 随机 5 种鸡 · 每窝 4 只"
	if not sim.deployed_uids.is_empty():
		var count := sim.deployed_uids.size()
		var types := {}
		for uid in sim.deployed_uids:
			var n := sim.roster_entry(uid)
			if not n.is_empty():
				types[String(n["type"])] = true
		farm_chick_hint.text = "%d 窝鸡在院子里晒太阳 · %d 种鸡" % [count, types.size()]


func _refresh_formation_buttons() -> void:
	for i in formation_buttons.size():
		var b := formation_buttons[i]
		var selected := i == sim.formation
		var bg := C_PANEL2.lightened(0.12) if selected else C_PANEL2
		var border := C_GOLD if selected else C_PANEL2.lightened(0.16)
		b.add_theme_stylebox_override("normal", _sb(bg, border, 2 if selected else 1, 8))
		b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.08), C_GOLD, 2, 8))
		b.add_theme_color_override("font_color", C_GOLD if selected else C_TEXT)
		b.add_theme_color_override("font_hover_color", C_GOLD if selected else C_TEXT)
	var f: Dictionary = D.formation_at(sim.formation)
	formation_desc.text = String(f["desc"])


func _nest_display_stats(nest: Dictionary) -> Dictionary:
	var t: Dictionary = D.type_by_id(String(nest["type"]))
	var tr: Dictionary = D.trait_by_id(String(nest["trait"]))
	var lvl := int(nest["level"])
	var hp := float(t["hp"]) * (1.0 + 0.22 * (lvl - 1)) * float(tr.get("hp", 1.0))
	var atk := float(t["atk"]) * (1.0 + 0.20 * (lvl - 1)) * float(tr.get("atk", 1.0))
	var interval := float(t["interval"]) * maxf(0.5, 1.0 - 0.02 * (lvl - 1)) \
		* float(tr.get("interval", 1.0))
	var rng := float(t["range"]) * float(tr.get("range", 1.0))
	return {"hp": hp, "atk": atk, "interval": interval, "range": rng}


func _refresh_farm_chicks() -> void:
	var palette: Array[int] = []
	for nest in sim.roster:
		palette.append(int(nest["type_idx"]))
	if palette.is_empty():
		palette = [0, 1, 2]
	for i in farm_chicks.size():
		var info: Dictionary = farm_chicks[i]
		var sp: Sprite2D = info["sprite"]
		var type_idx := palette[i % palette.size()]
		info["type_idx"] = type_idx
		sp.texture = chicken_atlas
		sp.hframes = ART.CHICKEN_COLS
		sp.vframes = ART.CHICKEN_ROWS
		sp.frame = type_idx * ART.CHICKEN_COLS + (i % 2)
		sp.scale = Vector2(1.15, 1.15)
		sp.position = info["pos"]
		sp.visible = true


func _tick_farm(delta: float) -> void:
	farm_time += delta
	if farm_root == null or not farm_root.visible:
		return
	for i in farm_chicks.size():
		var info: Dictionary = farm_chicks[i]
		var sp: Sprite2D = info["sprite"]
		var pos: Vector2 = info["pos"]
		var target: Vector2 = info["target"]
		var pause: float = float(info["pause"]) - delta
		if pause <= 0.0:
			if view_rng.randf() < 0.35:
				info["target"] = Vector2(view_rng.randf_range(46, 330), view_rng.randf_range(420, 548))
				info["pause"] = view_rng.randf_range(1.2, 3.5)
			else:
				info["pause"] = 0.4
		var to := target - pos
		if to.length() > 3.0:
			var dir := to.normalized()
			pos += dir * 16.0 * delta
			info["dir"] = signf(dir.x)
		info["pos"] = pos
		sp.position = pos + Vector2(0, sin(farm_time * 2.2 + float(info["phase"])) * 1.5)
		sp.flip_h = float(info["dir"]) < 0.0
		var anim_frame := 0 if fmod(farm_time * 1.6 + float(info["phase"]), 1.0) < 0.6 else 1
		sp.frame = int(info.get("type_idx", 0)) * ART.CHICKEN_COLS + anim_frame


# ————————————————————————————————— 战斗 UI —————————————————————————————————

func _build_battle_ui() -> void:
	var left := _panel(battle_root, Rect2(16, 12, 360, 56), C_PANEL, 12)
	_icon(left, Vector2(10, 12), Vector2(32, 32), 1)
	_label(left, Vector2(48, 6), Vector2(70, 22), "鸡舍", 14, C_DIM)
	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(48, 30)
	bar_bg.size = Vector2(186, 12)
	bar_bg.color = Color(0.08, 0.10, 0.06, 0.9)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(bar_bg)
	battle_coop_fill = ColorRect.new()
	battle_coop_fill.position = Vector2(50, 32)
	battle_coop_fill.size = Vector2(182, 8)
	battle_coop_fill.color = C_GREEN
	battle_coop_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(battle_coop_fill)
	battle_coop_text = _label(left, Vector2(240, 8), Vector2(108, 38), "20 / 20", 15, C_TEXT,
		HORIZONTAL_ALIGNMENT_RIGHT, true)

	var center := _panel(battle_root, Rect2(392, 12, 480, 56), C_PANEL, 12)
	battle_wave_label = _label(center, Vector2(0, 2), Vector2(480, 24), "准备中", 18, C_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	battle_wave_sub = _label(center, Vector2(0, 39), Vector2(480, 14), "", 10, C_DIM,
		HORIZONTAL_ALIGNMENT_CENTER)
	for i in D.MAX_WAVES:
		var pip := ColorRect.new()
		pip.position = Vector2(153 + i * 28, 30)
		pip.size = Vector2(24, 7)
		pip.color = Color(0.34, 0.39, 0.29, 1.0)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(pip)
		battle_pips.append(pip)

	var right := _panel(battle_root, Rect2(888, 12, 376, 56), C_PANEL, 12)
	_icon(right, Vector2(10, 14), Vector2(28, 28), 0)
	battle_earned_label = _label(right, Vector2(42, 8), Vector2(110, 40), "谷粒 +0", 14, C_GOLD)
	_icon(right, Vector2(150, 14), Vector2(28, 28), 3)
	battle_kill_label = _label(right, Vector2(182, 8), Vector2(54, 40), "0", 14, C_TEXT)
	battle_pause_button = _button(right, Rect2(238, 8, 54, 40), "II", 17,
		func() -> void: _toggle_pause(), C_PANEL2, C_TEXT, true)
	battle_pause_button.tooltip_text = "暂停（空格）"
	battle_speed_button = _button(right, Rect2(300, 8, 64, 40), "×1", 17,
		func() -> void: _cycle_speed(), C_PANEL2, C_GOLD, true)
	battle_speed_button.tooltip_text = "倍速（M）"

	boss_panel = _panel(battle_root, Rect2(440, 76, 400, 36), C_PANEL, 10)
	boss_name = _label(boss_panel, Vector2(10, 2), Vector2(170, 18), "荒原角王", 12, C_GOLD,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	var boss_bg := ColorRect.new()
	boss_bg.position = Vector2(120, 12)
	boss_bg.size = Vector2(266, 12)
	boss_bg.color = Color(0.08, 0.10, 0.06, 0.9)
	boss_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.add_child(boss_bg)
	boss_fill = ColorRect.new()
	boss_fill.position = Vector2(122, 14)
	boss_fill.size = Vector2(262, 8)
	boss_fill.color = Color("#d95a3f")
	boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.add_child(boss_fill)
	boss_panel.visible = false

	var bottom := _panel(battle_root, Rect2(16, 644, 1248, 64), C_PANEL, 12)
	squad_bar = Control.new()
	squad_bar.position = Vector2(6, 4)
	squad_bar.size = Vector2(1236, 56)
	squad_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(squad_bar)

	banner_label = _label(battle_root, Vector2(240, 190), Vector2(800, 64), "", 38, C_GOLD,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	banner_label.add_theme_color_override("font_outline_color", C_OUTLINE)
	banner_label.add_theme_constant_override("outline_size", 10)
	banner_label.visible = false
	banner_label.modulate = Color(1, 1, 1, 0)


func _build_battle_chips() -> void:
	for c in squad_bar.get_children():
		c.visible = false
		c.queue_free()
	squad_chips.clear()
	var info := sim.battle_squad_info()
	for i in info.size():
		var d: Dictionary = info[i]
		var rect := Rect2(i * 206.0, 0, CHIP_W, 54)
		var p := _panel(squad_bar, rect, C_CARD, 8, Color(0.30, 0.38, 0.24, 0.7), 1)
		var tr := TextureRect.new()
		tr.texture = _chicken_tex(int(d["type_idx"]))
		tr.position = Vector2(4, 8)
		tr.size = Vector2(34, 34)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(tr)
		var type_name := String(D.TYPES[int(d["type_idx"])]["name"])
		_label(p, Vector2(42, 2), Vector2(104, 17), "%s · %s" % [type_name, String(d["name"])],
			11, C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
		var trd: Dictionary = D.trait_by_id(String(d["trait"]))
		_label(p, Vector2(42, 18), Vector2(104, 14), "%s · Lv.%d" % [String(trd["name"]), int(d["level"])],
			9, C_PURPLE)
		var pips: Array[ColorRect] = []
		for j in D.SQUAD_SIZE:
			var pip := ColorRect.new()
			pip.position = Vector2(42 + j * 10, 35)
			pip.size = Vector2(7, 6)
			pip.color = C_GREEN
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(pip)
			pips.append(pip)
		var hp_bg := ColorRect.new()
		hp_bg.position = Vector2(100, 36)
		hp_bg.size = Vector2(92, 5)
		hp_bg.color = Color(0.07, 0.09, 0.05, 0.9)
		hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(hp_bg)
		var hp_fill := ColorRect.new()
		hp_fill.position = Vector2(101, 37)
		hp_fill.size = Vector2(90, 3)
		hp_fill.color = C_GREEN
		hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(hp_fill)
		var alive_label := _label(p, Vector2(146, 2), Vector2(46, 16),
			"%d/%d" % [int(d["alive"]), D.SQUAD_SIZE], 10, C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		squad_chips.append({"panel": p, "pips": pips, "hp_fill": hp_fill,
			"alive_label": alive_label})


func _refresh_battle_hud(delta: float) -> void:
	hud_tick -= delta
	if hud_tick > 0.0:
		return
	hud_tick = 0.08
	var frac := float(sim.coop_hp) / float(D.COOP_MAX_HP)
	battle_coop_fill.size.x = 182.0 * clampf(frac, 0.0, 1.0)
	battle_coop_fill.color = C_GREEN if frac > 0.5 else (C_GOLD if frac > 0.25 else C_RED)
	battle_coop_text.text = "%d / %d" % [sim.coop_hp, D.COOP_MAX_HP]
	battle_earned_label.text = "谷粒 +%d" % sim.grain_earned
	battle_kill_label.text = "%d" % sim.kills
	var wn := sim.wave_number()
	if sim.wave_active:
		battle_wave_label.text = "第 %d / %d 波" % [wn, D.MAX_WAVES]
		battle_wave_sub.text = "魔物剩余 %d · 击杀 %d" % [sim.alive_monsters(), sim.kills]
	elif wn < D.MAX_WAVES and sim.phase == ChickenSim.PHASE_BATTLE:
		battle_wave_label.text = "第 %d / %d 波 · 整备" % [mini(wn + 1, D.MAX_WAVES), D.MAX_WAVES]
		battle_wave_sub.text = "下一波 %.1fs" % maxf(0.0, sim.wave_timer)
	else:
		battle_wave_label.text = "战斗结束" if sim.phase == ChickenSim.PHASE_RESULT else "准备中"
		battle_wave_sub.text = ""
	for i in battle_pips.size():
		if i < wn:
			battle_pips[i].color = C_GREEN.darkened(0.15)
		elif i == wn and sim.wave_active:
			battle_pips[i].color = C_GOLD
		else:
			battle_pips[i].color = Color(0.34, 0.39, 0.29, 1.0)
	battle_speed_button.text = "×%d" % int(sim.speed)
	for i in squad_chips.size():
		var chip: Dictionary = squad_chips[i]
		var info := sim.battle_squad_info()
		if i >= info.size():
			continue
		var d: Dictionary = info[i]
		var alive := int(d["alive"])
		var pips: Array = chip["pips"]
		for j in pips.size():
			var pip: ColorRect = pips[j]
			pip.color = C_GREEN if j < alive else Color(0.25, 0.28, 0.22, 0.8)
		var alive_label: Label = chip["alive_label"]
		alive_label.text = "%d/%d" % [alive, D.SQUAD_SIZE]
		var hp_fill: ColorRect = chip["hp_fill"]
		var hp_frac := sim.nest_hp_frac(i)
		hp_fill.size.x = 90.0 * hp_frac
		hp_fill.color = C_GREEN if hp_frac > 0.5 else (C_GOLD if hp_frac > 0.25 else C_RED)
	var boss_idx := _boss_index()
	if boss_idx >= 0:
		boss_panel.visible = true
		var bfrac := clampf(sim.monster_hp[boss_idx] / maxf(1.0, sim.monster_max_hp[boss_idx]), 0.0, 1.0)
		boss_fill.size.x = 262.0 * bfrac
		boss_name.text = "荒原角王 %.0f%%" % (bfrac * 100.0)
	else:
		boss_panel.visible = false


func _boss_index() -> int:
	for i in D.MONSTER_MAX:
		if sim.monster_alive[i] == 1 and sim.monster_type[i] == D.monster_index("boss"):
			return i
	return -1


# ————————————————————————————————— 视图同步 —————————————————————————————————

func _sync_battle_view() -> void:
	var mm := chicken_mm.multimesh
	for i in D.CHICKEN_MAX:
		if sim.chicken_alive[i] == 1:
			var pos: Vector2 = sim.chicken_pos[i]
			var typ := sim.chicken_type[i]
			var frame := 0
			if sim.chicken_attack_t[i] > 0.0:
				frame = 2
			elif sim.chicken_hurt_t[i] > 0.0:
				frame = 3
			else:
				frame = 0 if fmod(sim.battle_time * 2.4 + float(i) * 0.37, 1.0) < 0.62 else 1
			var scale := 64.0
			var t := Transform2D(0.0, Vector2(scale, scale), 0.0, pos + Vector2(0, -26))
			mm.set_instance_transform_2d(i, t)
			mm.set_instance_custom_data(i, Color(typ, frame, 1.0 if sim.chicken_flash[i] > 0.0 else 0.0, 0.0))
			mm.set_instance_color(i, Color.WHITE)
		else:
			mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2.ZERO, 0.0, Vector2(-200, -200)))
	var mm2 := monster_mm.multimesh
	for i in D.MONSTER_MAX:
		var typ := sim.monster_type[i]
		if sim.monster_alive[i] == 1 and typ != D.monster_index("boss"):
			var pos: Vector2 = sim.monster_pos[i]
			var frame := 0
			if sim.monster_attack_t[i] > 0.0:
				frame = 2
			elif sim.monster_flash[i] > 0.0:
				frame = 3
			else:
				frame = 0 if fmod(sim.battle_time * 3.2 + float(i) * 0.53, 1.0) < 0.6 else 1
			var scale := 78.0
			var t := Transform2D(0.0, Vector2(-scale, scale), 0.0, pos + Vector2(0, -30))
			mm2.set_instance_transform_2d(i, t)
			mm2.set_instance_custom_data(i, Color(typ, frame, 1.0 if sim.monster_flash[i] > 0.0 else 0.0, 0.0))
			mm2.set_instance_color(i, Color.WHITE)
		else:
			mm2.set_instance_transform_2d(i, Transform2D(0.0, Vector2.ZERO, 0.0, Vector2(-200, -200)))
	var bi := _boss_index()
	if bi >= 0:
		boss_sprite.visible = true
		boss_sprite.position = sim.monster_pos[bi] + Vector2(0, -82)
		var bf := 0
		if sim.monster_windup[bi] > 0.0 or sim.monster_attack_t[bi] > 0.0:
			bf = 2
		elif sim.monster_flash[bi] > 0.0:
			bf = 3
		else:
			bf = 0 if fmod(sim.battle_time * 1.6, 1.0) < 0.6 else 1
		boss_sprite.frame = bf
		boss_sprite.modulate = Color(1.0, 0.86, 0.82) if sim.monster_flash[bi] > 0.0 else Color.WHITE
	else:
		boss_sprite.visible = false
	# 屏幕震动
	if shake_t > 0.0:
		var mag := shake_mag * clampf(shake_t * 8.0, 0.0, 1.0)
		battle_world.position = Vector2(view_rng.randf_range(-mag, mag), view_rng.randf_range(-mag, mag))
	else:
		battle_world.position = Vector2.ZERO
	overlay.queue_redraw()


func _tick_visual(delta: float) -> void:
	shake_t = maxf(0.0, shake_t - delta)
	for i in fx.size():
		var f: Dictionary = fx[i]
		f["t"] = float(f["t"]) + delta
	for i in range(fx.size() - 1, -1, -1):
		if float(fx[i]["t"]) >= float(fx[i]["dur"]):
			fx.remove_at(i)
	for i in floaters.size():
		var fl: Dictionary = floaters[i]
		if float(fl["dur"]) <= 0.0:
			continue
		var l: Label = fl["label"]
		fl["t"] = float(fl["t"]) + delta
		var tt: float = float(fl["t"])
		var dur: float = float(fl["dur"])
		l.position.y -= float(fl["vy"]) * delta
		l.modulate.a = clampf(1.0 - tt / dur, 0.0, 1.0)
		if tt >= dur:
			fl["dur"] = 0.0
			l.visible = false


func _update_toast(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t <= 0.0:
			toast_label.visible = false
			toast_bg.visible = false
		elif toast_t < 0.45:
			var a := clampf(toast_t / 0.45, 0.0, 1.0)
			toast_label.modulate.a = a
			toast_bg.modulate.a = a


func _update_banner(delta: float) -> void:
	if banner_t > 0.0:
		banner_t -= delta
		var a := clampf(banner_t / 0.4, 0.0, 1.0)
		banner_label.modulate.a = a
		if banner_t <= 0.0:
			banner_label.visible = false


# ————————————————————————————————— 事件 —————————————————————————————————

func _consume_events() -> void:
	if sim == null:
		return
	for e in sim.take_events():
		var kind := String(e.get("kind", ""))
		match kind:
			"toast":
				_toast(String(e.get("text", "")))
			"hatch":
				_spawn_farm_fx()
			"feed":
				_toast("喂饱了，属性提升！")
			"sell":
				_toast("卖出 +%d 谷" % int(e.get("refund", 0)))
			"deploy", "undeploy", "formation":
				pass
			"battle_start":
				_enter_battle_view()
			"wave_start":
				var label := String(e.get("label", "新一波"))
				if bool(e.get("boss", false)):
					_banner("首领来袭！荒原角王")
				else:
					_banner(label)
					_toast("%s 来了" % label)
			"spawn":
				_spawn_fx("spawn", _event_pos(e), 0.4, C_DIM)
			"attack":
				var tid := int(e.get("type", 0))
				if tid == D.type_index("slinger"):
					_spawn_fx("shoot", _event_pos(e), 0.18, C_GOLD)
				elif tid == D.type_index("bomber"):
					_spawn_fx("lob", _event_pos(e), 0.2, C_ORANGE)
				else:
					_spawn_fx("slash", _event_pos(e), 0.18, C_TEXT)
			"hit":
				_spawn_fx("spark", _event_pos(e), 0.2, C_GOLD)
				_spawn_floater(_event_pos(e) + Vector2(view_rng.randf_range(-8, 8), -10),
					str(int(round(float(e.get("dmg", 0.0))))), C_TEXT, 15)
			"arrow_hit":
				_spawn_fx("spark", _event_pos(e), 0.16, C_DIM)
			"monster_dead":
				var mpos := _event_pos(e)
				_spawn_fx("feather", mpos, 0.55, Color("#cfc7ae"))
				_spawn_floater(mpos + Vector2(0, -20), "+%d 谷" % int(e.get("reward", 0)),
					C_GOLD, 13)
				var typ := int(e.get("type", 0))
				if typ == D.monster_index("golem") or typ == D.monster_index("boss"):
					_do_hitstop(0.05 if typ != D.monster_index("boss") else 0.12)
					_do_shake(4.0 if typ != D.monster_index("boss") else 9.0)
			"chicken_dead":
				_spawn_fx("feather", _event_pos(e), 0.6, Color("#fff3d6"))
				_spawn_fx("dust", _event_pos(e), 0.4, Color("#d8c9a4"))
			"chicken_hit":
				pass
			"monster_attack":
				_spawn_fx("claw", _event_pos(e), 0.18, C_RED)
			"heal":
				_spawn_fx("heal", _event_pos(e) + Vector2(0, -16), 0.5, C_TEAL)
				_spawn_floater(_event_pos(e) + Vector2(0, -30), "+", C_TEAL, 14)
			"skill":
				var skill := String(e.get("skill", "技能"))
				_toast(skill)
				var stype := int(e.get("type", 0))
				var spos := _event_pos(e)
				if stype == D.type_index("slinger"):
					var tp: Vector2 = e.get("target", spos)
					_spawn_fx("beam", spos, 0.4, C_GOLD, tp)
				elif stype == D.type_index("bomber"):
					_spawn_fx("explosion", spos, 0.5, C_ORANGE)
				else:
					_spawn_fx("skill_ring", spos, 0.55, C_GOLD)
			"lob":
				_spawn_fx("lob", _event_pos(e), 0.2, C_ORANGE)
			"explode":
				_spawn_fx("explosion", _event_pos(e), 0.45, C_ORANGE)
				_do_shake(3.0)
			"leak":
				coop_flash_t = 0.45
				_spawn_fx("dust", Vector2(190, 380), 0.5, Color("#e8b27a"))
				_spawn_floater(Vector2(200, 330), "-%d 鸡舍" % int(e.get("damage", 1)), C_RED, 16)
				_do_shake(7.0)
			"boss_telegraph":
				_spawn_fx("warning", _event_pos(e), 0.85, C_RED)
				_toast("荒原角王准备重砸！")
			"boss_slam":
				_spawn_fx("shockwave", _event_pos(e), 0.55, C_ORANGE)
				_do_shake(9.0)
			"boss_summon":
				_spawn_fx("skill_ring", _event_pos(e), 0.7, C_PURPLE)
				_toast("荒原角王召唤了帮手")
			"boss_dead":
				_spawn_fx("explosion", _event_pos(e), 0.9, C_GOLD)
				_banner("荒原角王倒下了！")
			"wave_clear":
				_toast("第 %d 波清空 +%d 谷" % [int(e.get("wave", 0)), int(e.get("bonus", 0))])
			"battle_end":
				pass
			"result":
				_show_result(bool(e.get("win", false)))
			"return_farm":
				_show_farm()
			_:
				pass


func _event_pos(e: Dictionary) -> Vector2:
	var p: Vector2 = e.get("pos", Vector2(640, 360))
	return p


func _spawn_fx(kind: String, pos: Vector2, dur: float, color: Color,
		extra: Vector2 = Vector2.ZERO) -> void:
	if fx.size() > 90:
		fx.remove_at(0)
	fx.append({"kind": kind, "pos": pos, "t": 0.0, "dur": dur, "color": color, "extra": extra})


func _spawn_floater(pos: Vector2, text: String, color: Color, fsize: int) -> void:
	for f in floaters:
		if float(f["dur"]) <= 0.0:
			var l: Label = f["label"]
			l.text = text
			l.add_theme_font_size_override("font_size", fsize)
			l.add_theme_color_override("font_color", color)
			l.position = pos - Vector2(90, 13)
			l.visible = true
			l.modulate.a = 1.0
			f["t"] = 0.0
			f["dur"] = 0.72
			f["vy"] = 46.0
			return


func _spawn_farm_fx() -> void:
	# 农场孵化时的小提示（战斗 FX 层只在战斗时绘制）。
	pass


func _do_hitstop(seconds: float) -> void:
	hitstop_t = maxf(hitstop_t, seconds)


func _do_shake(mag: float) -> void:
	shake_mag = maxf(shake_mag * 0.7, mag)
	shake_t = 0.28


func _toast(text: String) -> void:
	if text == "":
		return
	toast_label.text = text
	toast_label.visible = true
	toast_bg.visible = true
	toast_label.modulate.a = 1.0
	toast_bg.modulate.a = 1.0
	toast_t = 2.2
	if sim != null and sim.phase == ChickenSim.PHASE_FARM:
		toast_bg.position = Vector2(16, 522)
		toast_bg.size = Vector2(340, 38)
		toast_label.position = Vector2(22, 524)
		toast_label.size = Vector2(328, 34)
	else:
		toast_bg.position = Vector2(430, 112)
		toast_bg.size = Vector2(420, 34)
		toast_label.position = Vector2(438, 114)
		toast_label.size = Vector2(404, 30)


func _banner(text: String) -> void:
	banner_label.text = text
	banner_label.visible = true
	banner_t = 1.8
	banner_label.modulate.a = 0.0
	var tw := create_tween()
	banner_label.modulate = Color(1, 1, 1, 0)
	tw.tween_property(banner_label, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.1)
	tw.tween_property(banner_label, "modulate:a", 0.0, 0.35)


# ————————————————————————————————— 绘制 —————————————————————————————————

func _draw_overlay() -> void:
	if sim == null or sim.phase == ChickenSim.PHASE_FARM:
		return
	if coop_flash_t > 0.0:
		var a := coop_flash_t / 0.45
		overlay.draw_rect(Rect2(24, 210, 250, 330), Color(1.0, 0.25, 0.15, 0.22 * a))
	# 影子
	for i in D.CHICKEN_MAX:
		if sim.chicken_alive[i] == 1:
			var p: Vector2 = sim.chicken_pos[i]
			overlay.draw_circle(p + Vector2(0, 2), 13.0, Color(0.07, 0.06, 0.04, 0.20))
	for i in D.MONSTER_MAX:
		if sim.monster_alive[i] == 1:
			var p2: Vector2 = sim.monster_pos[i]
			var r := 20.0
			if sim.monster_type[i] == D.monster_index("golem"):
				r = 28.0
			elif sim.monster_type[i] == D.monster_index("boss"):
				r = 46.0
			overlay.draw_circle(p2 + Vector2(0, 2), r, Color(0.07, 0.06, 0.04, 0.24))
	# 鸡血条
	for i in D.CHICKEN_MAX:
		if sim.chicken_alive[i] == 1 and sim.chicken_hp[i] < sim.chicken_max_hp[i] - 0.5:
			var p3: Vector2 = sim.chicken_pos[i] + Vector2(-14, -52)
			_bar(p3, 28.0, 4.0, sim.chicken_hp[i] / maxf(1.0, sim.chicken_max_hp[i]), C_GREEN)
		if sim.chicken_alive[i] == 1 and sim.chicken_shield[i] > 0.0:
			var p4: Vector2 = sim.chicken_pos[i] + Vector2(-14, -56)
			overlay.draw_rect(Rect2(p4, Vector2(28, 2)), Color(0.55, 0.85, 1.0, 0.85))
	# 怪血条
	for i in D.MONSTER_MAX:
		if sim.monster_alive[i] == 1:
			var typ := sim.monster_type[i]
			var p5: Vector2 = sim.monster_pos[i] + Vector2(-17, -62 if typ != D.monster_index("boss") else -150)
			var w := 34.0 if typ != D.monster_index("golem") else 44.0
			if typ == D.monster_index("boss"):
				w = 120.0
			_bar(p5 - Vector2((w - 34.0) * 0.5, 0.0), w, 4.0,
				sim.monster_hp[i] / maxf(1.0, sim.monster_max_hp[i]), C_RED)
	# 投射物
	for i in D.PROJECTILE_MAX:
		if sim.proj_alive[i] == 0:
			continue
		if sim.proj_kind[i] == 0:
			var a: Vector2 = sim.proj_prev[i]
			var b: Vector2 = sim.proj_pos[i]
			overlay.draw_line(a, b, Color("#f6e2a8"), 2.5)
			overlay.draw_circle(b, 3.0, Color("#f2b24a"))
		else:
			var f := clampf(sim.proj_t[i] / maxf(0.01, sim.proj_dur[i]), 0.0, 1.0)
			var base: Vector2 = sim.proj_pos[i]
			var vis := base + Vector2(0, -sin(f * PI) * 48.0)
			overlay.draw_circle(vis, 8.0, Color("#f4e4c6"))
			overlay.draw_circle(vis, 5.0, Color("#e05a4e"))
			overlay.draw_line(vis + Vector2(0, -6), vis + Vector2(4, -11), Color("#ffd166"), 2.0)
	# FX
	for f in fx:
		_draw_fx(f)
	# 首领预警圈
	for i in D.MONSTER_MAX:
		if sim.monster_alive[i] == 1 and sim.monster_type[i] == D.monster_index("boss"):
			if sim.monster_windup[i] > 0.0:
				var r := 150.0 * (1.0 - sim.monster_windup[i] / 0.85)
				overlay.draw_arc(sim.monster_pos[i], maxf(8.0, r), 0.0, TAU, 48,
					Color(1.0, 0.25, 0.18, 0.55), 3.0)
	# 边缘暗角（战斗可读性）
	overlay.draw_rect(Rect2(0, 0, 1280, 6), Color(0.05, 0.06, 0.04, 0.5))
	overlay.draw_rect(Rect2(0, 714, 1280, 6), Color(0.05, 0.06, 0.04, 0.5))


func _bar(pos: Vector2, w: float, h: float, frac: float, col: Color) -> void:
	overlay.draw_rect(Rect2(pos, Vector2(w + 2, h + 2)), Color(0.08, 0.06, 0.04, 0.9))
	var f := clampf(frac, 0.0, 1.0)
	overlay.draw_rect(Rect2(pos + Vector2(1, 1), Vector2(w * f, h)), col)


func _draw_fx(f: Dictionary) -> void:
	var kind := String(f["kind"])
	var pos: Vector2 = f["pos"]
	var t: float = float(f["t"])
	var dur: float = maxf(0.01, float(f["dur"]))
	var a := clampf(1.0 - t / dur, 0.0, 1.0)
	var col: Color = f["color"]
	var extra: Vector2 = f["extra"]
	match kind:
		"slash":
			overlay.draw_arc(pos + Vector2(6, -18), 16.0 + 12.0 * (1.0 - a), -0.9, 0.9, 14,
				Color(col, a), 3.0)
		"claw":
			for k in 3:
				var ang := -0.7 + k * 0.35
				overlay.draw_line(pos + Vector2(0, -18),
					pos + Vector2(cos(ang), sin(ang)) * (18.0 + 8.0 * a),
					Color(1.0, 0.35, 0.3, a * 0.8), 2.0)
		"spark":
			for k in 5:
				var ang2 := k * TAU / 5.0 + 0.3
				overlay.draw_line(pos + Vector2(0, -18),
					pos + Vector2(0, -18) + Vector2(cos(ang2), sin(ang2)) * (10.0 + 16.0 * (1.0 - a)),
					Color(1.0, 0.9, 0.55, a), 2.0)
		"feather":
			for k in 6:
				var off := Vector2((k - 2.5) * 8.0 + sin(t * 7.0 + k) * 4.0, -30.0 * a - k * 3.0)
				overlay.draw_circle(pos + off, 3.2, Color(col, a * 0.9))
			overlay.draw_circle(pos + Vector2(0, -8), 10.0 * a, Color(0.85, 0.8, 0.7, a * 0.25))
		"heal":
			overlay.draw_arc(pos, 12.0 + 26.0 * (1.0 - a), 0.0, TAU, 24, Color(col, a), 3.0)
			for k in 3:
				overlay.draw_circle(pos + Vector2(sin(t * 6 + k * 2.1) * 14, -10 - k * 9), 2.5,
					Color(col, a))
		"explosion":
			overlay.draw_circle(pos, 18.0 + 52.0 * (1.0 - a), Color(1.0, 0.55, 0.16, a * 0.5))
			overlay.draw_arc(pos, 22.0 + 58.0 * (1.0 - a), 0.0, TAU, 32, Color(1.0, 0.85, 0.5, a), 3.0)
		"skill_ring":
			overlay.draw_arc(pos, 20.0 + 46.0 * (1.0 - a), 0.0, TAU, 32, Color(col, a), 4.0)
			overlay.draw_arc(pos, 32.0 + 56.0 * (1.0 - a), 0.0, TAU, 32, Color(1, 1, 1, a * 0.4), 1.5)
		"beam":
			var end := extra if extra != Vector2.ZERO else pos + Vector2(280, 0)
			overlay.draw_line(pos + Vector2(0, -20), end, Color(1.0, 0.85, 0.45, a), 4.0)
			overlay.draw_line(pos + Vector2(0, -20), end, Color(1, 1, 1, a * 0.5), 1.5)
		"warning":
			overlay.draw_arc(pos, 44.0, 0.0, TAU, 36, Color(1.0, 0.3, 0.2, 0.45 + 0.3 * sin(t * 18)), 3.0)
			overlay.draw_arc(pos, 22.0, 0.0, TAU, 24, Color(1.0, 0.4, 0.25, 0.35), 2.0)
		"shockwave":
			overlay.draw_arc(pos, 14.0 + 120.0 * (1.0 - a), 0.0, TAU, 40, Color(1.0, 0.7, 0.35, a), 5.0)
			overlay.draw_arc(pos, 8.0 + 80.0 * (1.0 - a), 0.0, TAU, 32, Color(1.0, 0.9, 0.6, a * 0.6), 3.0)
		"dust":
			for k in 5:
				var ang3 := k * TAU / 5.0
				overlay.draw_circle(pos + Vector2(cos(ang3), sin(ang3)) * (8.0 + 22.0 * (1.0 - a)),
					4.0 * a + 1.0, Color(col, a * 0.7))
		"spawn":
			overlay.draw_arc(pos + Vector2(0, -6), 10.0 + 20.0 * t / dur, 0.0, TAU, 18,
				Color(0.85, 0.9, 0.75, a * 0.6), 2.0)
		"lob":
			overlay.draw_arc(pos + Vector2(0, -20), 12.0, 0.0, TAU, 12, Color(1.0, 0.7, 0.3, a), 2.0)
		"confetti":
			for k in 18:
				var px := pos.x + (k - 9) * 42.0 + sin(t * 5.0 + k) * 30.0
				var py := pos.y - 220.0 * (1.0 - a) + (k % 4) * 26.0
				var palette: Array[Color] = [C_GOLD, C_GREEN, C_RED, C_BLUE]
				var c: Color = palette[k % 4]
				overlay.draw_rect(Rect2(Vector2(px, py), Vector2(5, 9)), Color(c, a))


func _draw_result_fx() -> void:
	pass


# ————————————————————————————————— 流程 —————————————————————————————————

func _show_farm() -> void:
	if sim.phase != ChickenSim.PHASE_FARM:
		sim.return_to_farm()
	farm_root.visible = true
	battle_root.visible = false
	farm_world.visible = true
	battle_world.visible = false
	_hide_modals()
	_rebuild_farm_ui()


func _enter_battle_view() -> void:
	farm_root.visible = false
	battle_root.visible = true
	farm_world.visible = false
	battle_world.visible = true
	battle_world.position = Vector2.ZERO
	_hide_modals()
	fx.clear()
	for f in floaters:
		var l: Label = f["label"]
		l.visible = false
		f["dur"] = 0.0
	_build_battle_chips()
	hud_tick = 0.0
	boss_panel.visible = false
	_refresh_battle_hud(1.0)


func _hide_modals() -> void:
	help_overlay.visible = false
	pause_overlay.visible = false
	result_overlay.visible = false


func _on_hatch() -> void:
	var r := sim.hatch()
	if not bool(r.get("ok", false)):
		_toast(String(r.get("reason", "现在不能孵化")))
	else:
		var nest: Dictionary = r.get("nest", {})
		var t: Dictionary = D.type_by_id(String(nest.get("type", "")))
		_toast("孵出了 %s · %s" % [String(t.get("name", "鸡")), String(nest.get("name", ""))])
	_consume_events()
	_rebuild_farm_ui()


func _on_feed(uid: int) -> void:
	var r := sim.feed(uid)
	if not bool(r.get("ok", false)):
		_toast(String(r.get("reason", "喂食失败")))
	else:
		_toast("喂食 -%d 谷 · 升级！" % int(r.get("cost", 0)))
	_consume_events()
	_rebuild_farm_ui()


func _on_sell(uid: int) -> void:
	var r := sim.sell(uid)
	if not bool(r.get("ok", false)):
		_toast(String(r.get("reason", "卖出失败")))
	else:
		_toast("卖出 +%d 谷" % int(r.get("refund", 0)))
	_consume_events()
	_rebuild_farm_ui()


func _on_deploy_toggle(uid: int) -> void:
	if sim.is_deployed(uid):
		sim.undeploy(uid)
	else:
		var r := sim.deploy(uid)
		if not bool(r.get("ok", false)):
			_toast(String(r.get("reason", "上阵失败")))
	_consume_events()
	_rebuild_farm_ui()


func _on_undeploy(uid: int) -> void:
	sim.undeploy(uid)
	_consume_events()
	_rebuild_farm_ui()


func _on_formation(index: int) -> void:
	sim.set_formation(index)
	_consume_events()
	_rebuild_farm_ui()


func _on_start_battle() -> void:
	var r := sim.start_battle()
	if not bool(r.get("ok", false)):
		_toast(String(r.get("reason", "现在不能出发")))
		return
	_consume_events()


func _toggle_pause() -> void:
	if sim.phase != ChickenSim.PHASE_BATTLE:
		return
	if pause_overlay.visible:
		pause_overlay.visible = false
		sim.paused = false
	else:
		sim.paused = true
		pause_overlay.visible = true
		_update_pause_stats()


func _update_pause_stats() -> void:
	pause_stats.text = "第 %d/%d 波 · 击杀 %d · 漏怪 %d · 鸡舍 %d/%d" % [
		sim.wave_number(), D.MAX_WAVES, sim.kills, sim.leaked, sim.coop_hp, D.COOP_MAX_HP]


func _cycle_speed() -> void:
	var steps: Array = D.SPEED_STEPS
	var current := steps.find(sim.speed)
	var next := (current + 1) % steps.size() if current >= 0 else 0
	sim.speed = float(steps[next])
	_toast("战斗速度 ×%d" % int(sim.speed))


func _show_result(win: bool) -> void:
	sim.paused = true
	last_result_win = win
	pause_overlay.visible = false
	result_overlay.visible = true
	for c in result_content.get_children():
		c.visible = false
		c.queue_free()
	var title := "胜利！" if win else "鸡舍被攻破了…"
	var sub := "六波魔物全部击退，鸡群回家加餐！" if win else "漏怪太多，鸡舍耐久归零。整备一下再来。"
	var title_col := C_GOLD if win else C_RED
	_label(result_content, Vector2(0, 8), Vector2(640, 54), title, 32, title_col,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	_label(result_content, Vector2(40, 64), Vector2(560, 28), sub, 14, C_DIM,
		HORIZONTAL_ALIGNMENT_CENTER)
	var mm := int(sim.battle_time) / 60
	var ss := int(sim.battle_time) % 60
	var stats := "用时 %02d:%02d    击杀 %d    漏怪 %d    鸡舍 %d/%d" % [
		mm, ss, sim.kills, sim.leaked, sim.coop_hp, D.COOP_MAX_HP
	]
	_label(result_content, Vector2(40, 102), Vector2(560, 28), stats, 15, C_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER)
	var total_gain := sim.grain_earned + sim.battle_bonus
	_label(result_content, Vector2(40, 138), Vector2(560, 30),
		"收获谷粒 +%d%s" % [total_gain, "（含胜利奖励 +%d）" % sim.battle_bonus if sim.battle_bonus > 0 else ""],
		18, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	if win:
		_button(result_content, Rect2(90, 210, 220, 54), "再来一局", 18,
			func() -> void: _retry_battle(), C_ORANGE, Color(0.18, 0.09, 0.03), true)
		_button(result_content, Rect2(330, 210, 220, 54), "返回农场", 18,
			func() -> void: _return_farm_from_result(), C_PANEL2, C_TEXT, true)
		_spawn_fx("confetti", Vector2(640, 420), 1.8, C_GOLD)
	else:
		_button(result_content, Rect2(70, 210, 230, 54), "重新整队", 18,
			func() -> void: _return_farm_from_result(), C_ORANGE, Color(0.18, 0.09, 0.03), true)
		_button(result_content, Rect2(340, 210, 230, 54), "新开一档", 18,
			func() -> void: _new_run_from_result(), C_PANEL2, C_TEXT, true)
	_label(result_content, Vector2(40, 278), Vector2(560, 22),
		"提示：用谷粒孵化新词条、喂食升级，再调整阵型试试。", 11, C_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER)


func _retry_battle() -> void:
	result_overlay.visible = false
	sim.paused = false
	if sim.phase == ChickenSim.PHASE_RESULT:
		sim.return_to_farm()
	_consume_events()
	var r := sim.start_battle()
	if bool(r.get("ok", false)):
		_consume_events()
	else:
		_show_farm()


func _return_farm_from_result() -> void:
	result_overlay.visible = false
	sim.paused = false
	if sim.phase == ChickenSim.PHASE_RESULT:
		sim.return_to_farm()
	_consume_events()
	_show_farm()


func _new_run_from_result() -> void:
	result_overlay.visible = false
	sim.paused = false
	sim.restart_run()
	_consume_events()
	_show_farm()


# ————————————————————————————————— 覆盖层 —————————————————————————————————

func _build_help_overlay() -> void:
	help_overlay = Control.new()
	help_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	help_overlay.visible = false
	modal_layer.add_child(help_overlay)
	help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.02, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	help_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := _panel(help_overlay, Rect2(250, 92, 780, 536), C_PANEL, 16,
		Color(0.42, 0.50, 0.32, 0.8), 2)
	_label(panel, Vector2(28, 16), Vector2(500, 40), "怎么玩 · 咯咯农场", 26, C_TEXT,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	var body := ""
	body += "① 孵化：14 谷一窝，随机 5 种鸡之一，每窝 4 只，并附带 1 个随机词条。\n"
	body += "② 养成：喂食让整窝升级（生命/攻击/射程提高）；卖出返还部分谷粒。\n"
	body += "③ 编队：最多上阵 6 窝（24 只）。注意羁绊——同类型 2 窝或 3 种不同鸡会触发加成。\n"
	body += "④ 阵型：锋矢（攻高血薄）、方圆（血厚攻低）、雁行（远程射程/攻击提升）。\n"
	body += "⑤ 出发：鸡群自动索敌、攻击、放技能。魔物沿小路冲向鸡舍，漏怪扣耐久。\n"
	body += "⑥ 目标：撑过 6 波（最后一波是首领）。赚谷粒，回来继续孵、喂、换阵容。\n"
	body += "\n词条：健壮 +25% 生命 · 快啄 +15% 攻速 · 锐喙 +18% 攻击 · 远眺 +22% 射程 ·\n"
	body += "群胆 全队 +8% 攻击（光环）· 嗜血 造成伤害回复 18%。\n"
	body += "羁绊：铁壁同心（2 铁羽卫）· 万箭齐发（2 弹弓手）· 妙手回春（2 药草鸡）·\n"
	body += "百鸡争鸣（3 种鸡）。\n"
	body += "\n快捷键：空格 出发/暂停 · 1/2/3 阵型 · M 倍速 · R 结算后重开 · H 帮助"
	help_body = _label(panel, Vector2(28, 70), Vector2(724, 380), body, 14, C_DIM)
	help_body.clip_text = false
	help_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(panel, Rect2(310, 468, 160, 48), "知道了", 17,
		func() -> void: help_overlay.visible = false, C_ORANGE, Color(0.18, 0.09, 0.03), true)
	_label(panel, Vector2(28, 500), Vector2(300, 20),
		"原创玩法切片 · 参考视频只做机制研究", 10, C_MUTED)


func _toggle_help() -> void:
	help_overlay.visible = not help_overlay.visible


func _build_pause_overlay() -> void:
	pause_overlay = Control.new()
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.visible = false
	modal_layer.add_child(pause_overlay)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.02, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := _panel(pause_overlay, Rect2(400, 200, 480, 300), C_PANEL, 16,
		Color(0.42, 0.50, 0.32, 0.8), 2)
	_label(panel, Vector2(0, 18), Vector2(480, 40), "暂停", 28, C_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER, true)
	pause_stats = _label(panel, Vector2(20, 66), Vector2(440, 24), "", 12, C_DIM,
		HORIZONTAL_ALIGNMENT_CENTER)
	_button(panel, Rect2(90, 108, 300, 50), "继续战斗", 18,
		func() -> void: _toggle_pause(), C_ORANGE, Color(0.18, 0.09, 0.03), true)
	_button(panel, Rect2(90, 172, 300, 50), "返回农场", 16,
		func() -> void: _pause_return_farm(), C_PANEL2, C_TEXT)
	_label(panel, Vector2(0, 240), Vector2(480, 30), "空格 / ESC 继续", 11, C_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER)


func _pause_return_farm() -> void:
	pause_overlay.visible = false
	sim.paused = false
	if sim.phase == ChickenSim.PHASE_BATTLE or sim.phase == ChickenSim.PHASE_RESULT:
		sim.return_to_farm()
	_consume_events()
	_show_farm()


func _build_result_overlay() -> void:
	result_overlay = Control.new()
	result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	result_overlay.visible = false
	modal_layer.add_child(result_overlay)
	result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.02, 0.68)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	result_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := _panel(result_overlay, Rect2(320, 140, 640, 440), C_PANEL, 18,
		Color(0.42, 0.50, 0.32, 0.85), 2)
	result_content = Control.new()
	result_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(result_content)
	result_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ————————————————————————————————— 输入 —————————————————————————————————

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	match ke.keycode:
		KEY_SPACE:
			if help_overlay.visible:
				help_overlay.visible = false
			elif pause_overlay.visible:
				_toggle_pause()
			elif sim.phase == ChickenSim.PHASE_FARM:
				_on_start_battle()
			elif sim.phase == ChickenSim.PHASE_BATTLE:
				_toggle_pause()
		KEY_ESCAPE:
			if help_overlay.visible:
				help_overlay.visible = false
			elif pause_overlay.visible:
				_toggle_pause()
			elif sim.phase == ChickenSim.PHASE_BATTLE:
				_toggle_pause()
		KEY_H:
			if sim.phase == ChickenSim.PHASE_FARM:
				_toggle_help()
		KEY_1, KEY_2, KEY_3, KEY_KP_1, KEY_KP_2, KEY_KP_3:
			if sim.phase == ChickenSim.PHASE_FARM:
				var idx := 0
				if ke.keycode == KEY_2 or ke.keycode == KEY_KP_2:
					idx = 1
				elif ke.keycode == KEY_3 or ke.keycode == KEY_KP_3:
					idx = 2
				_on_formation(idx)
		KEY_M:
			if sim.phase == ChickenSim.PHASE_BATTLE:
				_cycle_speed()
		KEY_R:
			if sim.phase == ChickenSim.PHASE_RESULT:
				_retry_battle()


# ————————————————————————————————— 工具钩子 —————————————————————————————————

func tool_demo_farm() -> void:
	sim.debug_setup_demo_roster()
	_show_farm()


func tool_demo_battle() -> void:
	sim.debug_setup_demo_roster()
	var r := sim.start_battle()
	if bool(r.get("ok", false)):
		_consume_events()
		_enter_battle_view()


func tool_set_wave(wave: int) -> void:
	if sim.phase != ChickenSim.PHASE_BATTLE:
		return
	sim.debug_start_wave(wave)
	_consume_events()
	_build_battle_chips()
	_sync_battle_view()
	_refresh_battle_hud(1.0)


func tool_spawn(type_id: String, at: Vector2) -> void:
	sim.debug_spawn_monster(type_id, at)


func tool_kill_all_monsters() -> void:
	sim.debug_kill_all_monsters()


func tool_set_coop(value: int) -> void:
	sim.debug_set_coop_hp(value)


func tool_finish(win: bool) -> void:
	sim.debug_finish(win)
	_consume_events()


func tool_set_speed(value: float) -> void:
	sim.speed = value


func tool_set_paused(value: bool) -> void:
	sim.paused = value


func set_capture_mode(value: bool) -> void:
	capture_mode = value


func capture_step(delta: float) -> void:
	_tick_frame(delta, true)


func tool_advance(seconds: float, step: float = 1.0 / 60.0) -> void:
	var left := seconds
	while left > 0.0001:
		var d := minf(left, step)
		_tick_frame(d, true)
		left -= d


func tool_return_farm() -> void:
	_return_farm_from_result()


func tool_grant(grain_amount: int) -> void:
	sim.debug_grant(grain_amount)
	_consume_events()
	_rebuild_farm_ui()
