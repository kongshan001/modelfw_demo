class_name CharUI
extends Control

# 云璃 · 人物属性 — main UI controller.
#
# Builds the 1280x720 window (header, framed light-blue panel, character stage
# on the left, attribute panel on the right), the hover tooltip, the 加点方案
# dialog, the 重置属性 confirm, the generic info dialog, toast/FX layers, the
# reopen state and the F1 alignment overlay. All geometry comes from UILayout
# (measured from local-only reference frames); every pixel is drawn by this
# project (procedural primitives + original generated / hand-written assets).

signal panel_closed
signal panel_opened

const ICON_FILES := ["stat_hp", "stat_mp", "stat_atk", "stat_def", "stat_spd", "stat_spi"]
const LEFT_LABELS := ["气血", "魔法", "攻击", "防御", "速度", "灵力"]
const RIGHT_LABELS := ["体质", "魔力", "力量", "耐力", "敏捷", "潜力"]
const TITLE_CYCLE := ["云璃仙子", "灵汐传人", "青云客"]
const ADDED_LABEL := false

var state: CharState

# root layers
var _stage: Control
var _frame: GradientRect
var _rim: GradientRect
var _inner: GradientRect
var _chrome: DrawProxy
var _left_canvas: DrawProxy
var _char_tex: TextureRect
var _char_glow: TextureRect
var _char_area: Control

# header / panel markers
var _title_marker: Control
var _close_btn: RoundButton
var _tag_btn: TagPlaque

# left half
var _red_marker: Control
var _name_label: Label
var _sub_line: Label
var _pencil_marker: Control
var _level_label: Label
var _bang_btn: RoundButton
var _fashion: FashionBadge
var _help_btn: RoundButton
var _scheme_btns: Array = []
var _emblem_marker: Control
var _clan_label: Label
var _clan_pill: GradientRect
var _clan_value: Label
var _title_label: Label
var _title_pill: GradientRect
var _title_value: Label
var _refresh_btn: RoundButton

# right half
var _rank_btn: GlossButton
var _rank_value: Label
var _fame_label: Label
var _exp_label: Label
var _exp_bar: GradientBar
var _lvl_btn: GlossButton
var _gift_btn: RoundButton
var _vigor_label: Label
var _vigor_bar: GradientBar
var _use_btn: GlossButton
var _row_icons: Array = []
var _row_l_labels: Array = []
var _row_l_values: Array = []
var _row_r_labels: Array = []
var _row_r_values: Array = []
var _row_hits_l: Array = []
var _row_hits_r: Array = []
var _alloc_plus: Array = []
var _alloc_minus: Array = []
var _up_arrow: RoundButton
var _detail_proxy: DrawProxy
var _detail_open: bool = false
var _reset_btn: GlossButton

# overlays
var _tooltip: DrawProxy
var _tip_text: String = ""
var _tip_box: Rect2 = Rect2()
var _tip_alpha: float = 0.0
var _tip_tween: Tween
var _toast: DrawProxy
var _toast_text: String = ""
var _toast_alpha: float = 0.0
var _toast_tween: Tween
var _fx: FxLayer
var add_dialog: AddPointDialog
var reset_dialog: ResetDialog
var info_dialog: InfoDialog
var _reopen_root: Control
var _reopen_btn: GlossButton
var overlay: AlignOverlay
var _fps_label: Label
var _fps_visible: bool = false

# state flags
var _panel_open: bool = true
var _overlay_on: bool = false
var _overlay_t: float = 0.0
var _t: float = 0.0
var _closing: bool = false
var _title_cycle_idx: int = 0
var _last_values: Dictionary = {}


func setup(p_state: CharState) -> CharUI:
	state = p_state
	position = Vector2.ZERO
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	state.changed.connect(_on_state_changed)
	refresh()
	return self


func _build() -> void:
	# ---- scene background (original generated art)
	var bg := TextureRect.new()
	bg.texture = ThemeKit.tex("res://assets/bg/scene_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.position = Vector2.ZERO
	bg.size = Vector2(1280, 720)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.08, 0.16, 0.28)
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	# ---- stage: everything that opens/closes together
	_stage = Control.new()
	_stage.position = Vector2.ZERO
	_stage.size = Vector2(1280, 720)
	_stage.pivot_offset = Vector2(640, 375)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	var pf := UILayout.place("panel_frame")
	_frame = GradientRect.new()
	_frame.position = pf.position
	_stage.add_child(_frame)
	_frame.setup(pf.size, 16.0, ThemeKit.FRAME_TOP, ThemeKit.FRAME_BOTTOM, Color("06213f"), 2.5, 0.0)

	_rim = GradientRect.new()
	_rim.position = pf.position + Vector2(1.5, 1.5)
	_stage.add_child(_rim)
	_rim.setup(pf.size - Vector2(3.0, 3.0), 15.0, ThemeKit.FRAME_RIM, ThemeKit.FRAME_RIM_DEEP, Color(0, 0, 0, 0), 0.0, 0.0)

	var pi := UILayout.PANEL_INNER
	_inner = GradientRect.new()
	_inner.position = Vector2(pi[0], pi[1])
	_stage.add_child(_inner)
	_inner.setup(Vector2(pi[2], pi[3]), 10.0, ThemeKit.PANEL_TOP, ThemeKit.PANEL_BOTTOM, Color(1, 1, 1, 0.16), 1.5, 0.04,
		Color(1, 1, 1, 1), 0.10, ThemeKit.PANEL_MID, ThemeKit.PANEL_MID_POS, ThemeKit.PANEL_MID2, ThemeKit.PANEL_MID2_POS)

	# chrome (header strip, calligraphy title, ornaments, watermark, deco)
	_chrome = DrawProxy.new()
	_chrome.position = Vector2.ZERO
	_chrome.size = Vector2(1280, 720)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome.draw_requested.connect(_draw_chrome)
	_stage.add_child(_chrome)

	# F1 marker for the title block
	_title_marker = _marker(UILayout.place("title"))

	# close button (top-right, bronze round)
	_close_btn = RoundButton.new().setup(RoundButton.Style.BRONZE_CLOSE, "", UILayout.place_circle("close").size)
	_close_btn.position = UILayout.place_circle("close").position
	_close_btn.pressed.connect(func() -> void: close_panel())
	_stage.add_child(_close_btn)

	# left vertical tag 外观商城
	var tr := UILayout.place("left_tag")
	_tag_btn = TagPlaque.new()
	_tag_btn.position = tr.position
	_tag_btn.size = tr.size
	_tag_btn.pressed.connect(func() -> void: _open_info_shop())
	_stage.add_child(_tag_btn)

	_left_canvas = DrawProxy.new()
	_left_canvas.position = Vector2.ZERO
	_left_canvas.size = Vector2(1280, 720)
	_left_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_canvas.draw_requested.connect(_draw_left_canvas)
	_stage.add_child(_left_canvas)

	_build_left()
	_build_right()
	_build_overlays()
	_apply_boot_visibility()


func _marker(r: Rect2) -> Control:
	var m := Control.new()
	m.position = r.position
	m.size = r.size
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(m)
	return m


func _mk_label(text: String, font_size: int, color: Color, rect: Rect2, align: int, font: Font,
		outline: int = 0, outline_color: Color = Color(0.1, 0.24, 0.47, 0.9)) -> Label:
	# A Label can never be shorter than its line height, so each measured text
	# block is a fixed-size Control ("box") holding the Label centred inside.
	# F1 measures the box (= the layout slot from UILayout).
	var box := Control.new()
	box.position = rect.position
	box.size = rect.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(box)
	var line_h: float = font.get_height(font_size)
	var lbl := Label.new()
	lbl.text = text
	lbl.position = Vector2(0.0, (rect.size.y - line_h) * 0.5)
	lbl.size = Vector2(rect.size.x, line_h)
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", font)
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = font_size
	ls.font_color = color
	if outline > 0:
		ls.outline_size = outline
		ls.outline_color = outline_color
	lbl.label_settings = ls
	box.add_child(lbl)
	lbl.set_meta("box", box)
	return lbl


# ---------------------------------------------------------------- left half
func _build_left() -> void:
	_red_marker = _marker(UILayout.place_circle("red_emblem"))

	_name_label = _mk_label(state.name_text, 26, Color("ffffff"), UILayout.place("name_text"),
		HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font(), 4, Color("1b3f7a"))

	_sub_line = ThemeKit.make_label(_stage, "", 20, ThemeKit.TEXT_VALUE, Vector2(181.7, 129.0), Vector2(300, 24),
		HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font())

	_pencil_marker = _marker(UILayout.place_circle("pencil"))

	_level_label = _mk_label("95 级", 26, Color("ffffff"), UILayout.place("level_text"),
		HORIZONTAL_ALIGNMENT_CENTER, ThemeKit.bold_font(), 4, Color("1b3f7a"))

	_bang_btn = RoundButton.new().setup(RoundButton.Style.BLUE_ROUND, "!", UILayout.place_circle("bang").size)
	_bang_btn.position = UILayout.place_circle("bang").position
	_bang_btn.pressed.connect(_open_info_help)
	_stage.add_child(_bang_btn)

	# character stage
	var ca := Vector2(67.3, 153.4)
	_char_area = Control.new()
	_char_area.position = ca
	_char_area.size = Vector2(473.6, 363.7)
	_char_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_char_area)

	_char_glow = TextureRect.new()
	_char_glow.texture = ThemeKit.ui_tex("glow")
	_char_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_char_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_char_glow.position = Vector2(56, 20)
	_char_glow.size = Vector2(384, 350)
	_char_glow.modulate = Color(0.72, 0.92, 1.0, 0.62)
	_char_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_char_area.add_child(_char_glow)

	_char_tex = TextureRect.new()
	_char_tex.texture = ThemeKit.tex("res://assets/char/yunli.svg")
	_char_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_char_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_char_tex.position = Vector2(76, 2)
	_char_tex.size = Vector2(323, 340)
	_char_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_char_area.add_child(_char_tex)

	var fb := UILayout.place("fashion_badge")
	_fashion = FashionBadge.new()
	_fashion.position = fb.position - ca
	_fashion.size = fb.size
	_fashion.pressed.connect(_open_info_fashion)
	_char_area.add_child(_fashion)

	_help_btn = RoundButton.new().setup(RoundButton.Style.BLUE_ROUND, "?", UILayout.place_circle("help_circle").size)
	_help_btn.position = UILayout.place_circle("help_circle").position
	_help_btn.pressed.connect(_open_info_help)
	_stage.add_child(_help_btn)

	for i in range(3):
		var r := UILayout.place("btn%d" % i)
		var b := GlossButton.new().setup(str(i), GlossButton.Kind.BLUE, r.size, 22, 6.0)
		b.position = r.position
		var slot := i
		b.pressed.connect(func() -> void: _on_scheme_slot(slot))
		var tip: String = state.scheme_by_id(state.slot_scheme_ids[i])["label"]
		b.tooltip_text = "方案%d：%s" % [i, tip]
		_stage.add_child(b)
		_scheme_btns.append(b)

	_emblem_marker = _marker(UILayout.place_circle("emblem_circle"))

	var cl := UILayout.place("clan_label")
	_clan_label = _mk_label("帮派", 24, Color("ffffff"), cl, HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font(), 3, Color("1b3f7a"))
	var cp := UILayout.place("clan_pill")
	_clan_pill = GradientRect.new()
	_clan_pill.position = cp.position
	_stage.add_child(_clan_pill)
	_clan_pill.setup(cp.size, 6.0, Color("8ab8ea"), Color("5f92cf"), Color("4676b2"), 1.5, 0.45)
	_clan_value = ThemeKit.make_label(_stage, state.clan, 22, Color("ffffff"), cp.position + Vector2(18, 0),
		cp.size - Vector2(18, 0), HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font(), 2, Color("1d4a86"))

	var tl := UILayout.place("title_label")
	_title_label = _mk_label("称谓", 24, Color("ffffff"), tl, HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font(), 3, Color("1b3f7a"))
	var tp := UILayout.place("title_pill")
	_title_pill = GradientRect.new()
	_title_pill.position = tp.position
	_stage.add_child(_title_pill)
	_title_pill.setup(tp.size, 6.0, Color("8ab8ea"), Color("5f92cf"), Color("4676b2"), 1.5, 0.45)
	_title_value = ThemeKit.make_label(_stage, state.title, 22, Color("ffffff"), tp.position, tp.size,
		HORIZONTAL_ALIGNMENT_CENTER, ThemeKit.bold_font(), 2, Color("1d4a86"))

	_refresh_btn = RoundButton.new().setup(RoundButton.Style.BLUE_ROUND, "refresh", UILayout.place_circle("refresh").size)
	_refresh_btn.position = UILayout.place_circle("refresh").position
	_refresh_btn.pressed.connect(_on_cycle_title)
	_stage.add_child(_refresh_btn)


# ---------------------------------------------------------------- right half
func _build_right() -> void:
	var rp := UILayout.place("rank_pill")
	_rank_btn = GlossButton.new().setup("官职", GlossButton.Kind.BLUE, rp.size, 25, 8.0)
	_rank_btn.position = rp.position
	_rank_btn.pressed.connect(_open_info_rank)
	_stage.add_child(_rank_btn)

	var rv := UILayout.place("rank_value")
	_rank_value = _mk_label(state.rank, 25, ThemeKit.TEXT_INK, rv, HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font())

	var fm := UILayout.place("fame")
	_fame_label = _mk_label("名誉：%d" % state.fame, 26, ThemeKit.TEXT_VALUE, fm, HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font())

	var el := UILayout.place("exp_label")
	_exp_label = _mk_label("经验", 26, ThemeKit.TEXT_LABEL, el, HORIZONTAL_ALIGNMENT_CENTER, ThemeKit.bold_font())
	var eb := UILayout.place("exp_bar")
	_exp_bar = GradientBar.new().setup(GradientBar.Kind.EXP, "", eb.size, 17)
	_exp_bar.position = eb.position
	_stage.add_child(_exp_bar)

	var lb := UILayout.place("lvl_btn")
	_lvl_btn = GlossButton.new().setup("升级", GlossButton.Kind.BLUE, lb.size, 26, 8.0)
	_lvl_btn.position = lb.position
	_lvl_btn.pressed.connect(func() -> void: level_up())
	_stage.add_child(_lvl_btn)

	_gift_btn = RoundButton.new().setup(RoundButton.Style.BLUE_ROUND, "gift", UILayout.place_circle("gift").size)
	_gift_btn.position = UILayout.place_circle("gift").position
	_gift_btn.pressed.connect(_open_info_gift)
	_stage.add_child(_gift_btn)

	var vl := UILayout.place("vigor_label")
	_vigor_label = _mk_label("活力", 26, ThemeKit.TEXT_LABEL, vl, HORIZONTAL_ALIGNMENT_CENTER, ThemeKit.bold_font())
	var vb := UILayout.place("vigor_bar")
	_vigor_bar = GradientBar.new().setup(GradientBar.Kind.VIGOR, "", vb.size, 17)
	_vigor_bar.position = vb.position
	_stage.add_child(_vigor_bar)

	var ub := UILayout.place("use_btn")
	_use_btn = GlossButton.new().setup("使用", GlossButton.Kind.BLUE, ub.size, 26, 8.0)
	_use_btn.position = ub.position
	_use_btn.pressed.connect(func() -> void: use_vigor())
	_stage.add_child(_use_btn)

	# stat grid
	for i in range(6):
		var icon := TextureRect.new()
		icon.texture = ThemeKit.icon_tex(ICON_FILES[i])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_r := UILayout.snap(UILayout.row_icon_rect(i))
		icon.position = icon_r.position
		icon.size = icon_r.size
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(icon)
		_row_icons.append(icon)

		var ll := UILayout.snap(UILayout.row_left_label_rect(i))
		var lv := UILayout.snap(UILayout.row_left_value_rect(i))
		var rl := UILayout.snap(UILayout.row_right_label_rect(i))
		var rvv := UILayout.snap(UILayout.row_right_value_rect(i))
		_row_l_labels.append(_mk_label(LEFT_LABELS[i], 26, ThemeKit.TEXT_LABEL, ll, HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font()))
		_row_l_values.append(_mk_label("", 25, ThemeKit.TEXT_VALUE, lv, HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font()))
		_row_r_labels.append(_mk_label(RIGHT_LABELS[i], 26, ThemeKit.TEXT_LABEL, rl, HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.bold_font()))
		_row_r_values.append(_mk_label("", 25, ThemeKit.TEXT_VALUE, rvv, HORIZONTAL_ALIGNMENT_RIGHT, ThemeKit.bold_font()))

		# hover / click hit areas
		var hl := Control.new()
		hl.position = Vector2(612.0, UILayout.ROW_Y[i] - 17.0)
		hl.size = Vector2(388.0, 34.0)
		hl.mouse_filter = Control.MOUSE_FILTER_STOP
		hl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hl.mouse_entered.connect(_on_left_row_hover.bind(i))
		hl.mouse_exited.connect(_on_row_unhover)
		hl.gui_input.connect(_on_left_row_input.bind(i))
		_stage.add_child(hl)
		_row_hits_l.append(hl)

		var hr := Control.new()
		hr.position = Vector2(976.8, UILayout.ROW_Y[i] - 17.0)
		hr.size = Vector2(132.0, 34.0)
		hr.mouse_filter = Control.MOUSE_FILTER_STOP
		hr.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hr.mouse_entered.connect(_on_right_row_hover.bind(i))
		hr.mouse_exited.connect(_on_row_unhover)
		hr.gui_input.connect(_on_right_row_input.bind(i))
		_stage.add_child(hr)
		_row_hits_r.append(hr)

	# allocation +/− (added; visible only when there are potential points to spend)
	for i in range(5):
		var plus := RoundButton.new().setup(RoundButton.Style.CYAN_ROUND, "+", Vector2(24, 24))
		plus.position = Vector2(UILayout.ALLOC_PLUS_X - 12.0, UILayout.ROW_Y[i] - 12.0)
		plus.pressed.connect(_on_alloc_pressed.bind(i, 1))
		plus.visible = false
		_stage.add_child(plus)
		_alloc_plus.append(plus)
		var minus := RoundButton.new().setup(RoundButton.Style.BLUE_ROUND, "−", Vector2(24, 24))
		minus.position = Vector2(UILayout.ALLOC_MINUS_X - 12.0, UILayout.ROW_Y[i] - 12.0)
		minus.pressed.connect(_on_alloc_pressed.bind(i, -1))
		minus.visible = false
		_stage.add_child(minus)
		_alloc_minus.append(minus)

	_up_arrow = RoundButton.new().setup(RoundButton.Style.BLUE_ROUND, "↑", UILayout.place_circle("up_arrow").size)
	_up_arrow.position = UILayout.place_circle("up_arrow").position
	_up_arrow.pressed.connect(toggle_detail_card)
	_stage.add_child(_up_arrow)

	_detail_proxy = DrawProxy.new()
	_detail_proxy.position = Vector2(UILayout.DETAIL_CARD[0], UILayout.DETAIL_CARD[1])
	_detail_proxy.size = Vector2(UILayout.DETAIL_CARD[2], UILayout.DETAIL_CARD[3])
	_detail_proxy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_proxy.draw_requested.connect(_draw_detail_card)
	_detail_proxy.visible = false
	_stage.add_child(_detail_proxy)

	var rb := UILayout.place("reset_btn")
	_reset_btn = GlossButton.new().setup("重置属性", GlossButton.Kind.GOLD, rb.size, 28, 10.0)
	_reset_btn.position = rb.position
	_reset_btn.pressed.connect(func() -> void: request_reset())
	_stage.add_child(_reset_btn)


# ---------------------------------------------------------------- overlays
func _build_overlays() -> void:
	_fx = FxLayer.new().setup()
	add_child(_fx)

	add_dialog = AddPointDialog.new().setup(state)
	add_dialog.scheme_applied.connect(_on_scheme_applied)
	add_dialog.tab_changed.connect(func(_t: String) -> void: _sync_overlay_now())
	add_child(add_dialog)

	reset_dialog = ResetDialog.new().setup()
	reset_dialog.confirmed.connect(_on_reset_confirmed)
	add_child(reset_dialog)

	info_dialog = InfoDialog.new().setup()
	add_child(info_dialog)

	_tooltip = DrawProxy.new()
	_tooltip.position = Vector2.ZERO
	_tooltip.size = Vector2(1280, 720)
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.draw_requested.connect(_draw_tooltip)
	_tooltip.visible = false
	add_child(_tooltip)

	_toast = DrawProxy.new()
	_toast.position = Vector2.ZERO
	_toast.size = Vector2(1280, 720)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.draw_requested.connect(_draw_toast)
	_toast.visible = false
	add_child(_toast)

	# reopen state (after closing the panel)
	_reopen_root = Control.new()
	_reopen_root.position = Vector2.ZERO
	_reopen_root.size = Vector2(1280, 720)
	_reopen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reopen_root.visible = false
	add_child(_reopen_root)
	var rdim := ColorRect.new()
	rdim.color = Color(0.02, 0.06, 0.14, 0.55)
	rdim.position = Vector2.ZERO
	rdim.size = Vector2(1280, 720)
	rdim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reopen_root.add_child(rdim)
	_reopen_btn = GlossButton.new().setup("打开人物属性", GlossButton.Kind.GOLD, Vector2(280, 66), 30, 12.0)
	_reopen_btn.position = Vector2(500, 296)
	_reopen_btn.pressed.connect(func() -> void: open_panel())
	_reopen_root.add_child(_reopen_btn)
	ThemeKit.make_label(_reopen_root, "点击按钮，或按 Enter / P 重新打开 · F1 对齐检查 · F3 帧率", 20, Color(0.9, 0.96, 1.0, 0.92),
		Vector2(340, 380), Vector2(600, 30), HORIZONTAL_ALIGNMENT_CENTER, ThemeKit.body_font(), 2, Color(0.05, 0.14, 0.3, 0.8))

	_fps_label = ThemeKit.make_label(self, "", 14, Color(1.0, 0.95, 0.6), Vector2(6, 2), Vector2(320, 20),
		HORIZONTAL_ALIGNMENT_LEFT, ThemeKit.body_font(), 2, Color(0.02, 0.06, 0.14, 0.9))
	_fps_label.visible = false

	overlay = AlignOverlay.new()
	overlay.setup()
	add_child(overlay)


func _apply_boot_visibility() -> void:
	_panel_open = true
	_stage.visible = true
	_stage.modulate.a = 1.0
	_stage.scale = Vector2.ONE
	_reopen_root.visible = false


# ---------------------------------------------------------------- state sync
func _on_state_changed() -> void:
	refresh()


func refresh() -> void:
	var c := state.combat()
	_level_label.text = "%d 级" % state.level
	_sub_line.text = "%s  ·  战力 %s" % [state.sect, ThemeKit.format_grouped(state.power())]
	_rank_value.text = state.rank
	_fame_label.text = "名誉：%d" % state.fame
	_clan_value.text = state.clan
	_title_value.text = state.title
	_exp_bar.set_values(state.exp_now, state.exp_max, "%d/%d" % [state.exp_now, state.exp_max])
	_vigor_bar.set_values(state.vigor, state.vigor_max, "%d/%d" % [state.vigor, state.vigor_max])

	var left_texts := [state.hp_pair(), state.mp_pair(), str(c["攻击"]), str(c["防御"]), str(c["速度"]), str(c["灵力"])]
	for i in range(6):
		_set_value(i, _row_l_values[i], left_texts[i])
	var right_texts := [str(state.base[0]), str(state.base[1]), str(state.base[2]), str(state.base[3]), str(state.base[4]), str(state.potential)]
	for i in range(6):
		var lbl: Label = _row_r_values[i]
		var flash: bool = _last_values.has("r%d" % i) and lbl.text != right_texts[i]
		lbl.text = right_texts[i]
		if flash:
			_flash_label(lbl)
		_last_values["r%d" % i] = right_texts[i]
	# potential row turns gold-ish when points are available
	_row_r_labels[5].label_settings.font_color = Color("c27a1a") if state.potential > 0 else ThemeKit.TEXT_LABEL
	_row_r_values[5].label_settings.font_color = Color("c27a1a") if state.potential > 0 else ThemeKit.TEXT_VALUE

	# allocation buttons
	var show_alloc: bool = state.potential > 0 or state.allocated_total() > 0
	for i in range(5):
		_alloc_plus[i].visible = show_alloc
		_alloc_minus[i].visible = show_alloc and state.allocated_total() > 0
		_alloc_plus[i].set_disabled(not state.can_alloc(i))
		_alloc_minus[i].set_disabled(not state.can_dealloc(i))

	# scheme slot buttons
	for i in range(3):
		_scheme_btns[i].set_kind(GlossButton.Kind.CYAN if i == state.active_slot else GlossButton.Kind.BLUE)

	_detail_proxy.queue_redraw()
	_sync_overlay_now()


func _set_value(i: int, lbl: Label, text: String) -> void:
	var key := "l%d" % i
	var changed_prev: bool = _last_values.has(key) and _last_values[key] != text
	lbl.text = text
	_last_values[key] = text
	if changed_prev:
		_flash_label(lbl)


func _flash_label(lbl: Label) -> void:
	lbl.modulate = Color(1.25, 0.95, 0.55)
	var tw := create_tween()
	tw.tween_property(lbl, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	# gentle character breathing + glow pulse
	if _char_tex != null and _panel_open:
		_char_tex.position.y = 2.0 + sin(_t * 1.7) * 3.0
		_char_glow.modulate.a = 0.52 + 0.10 * sin(_t * 1.7 + 0.6)
	if _toast != null and _toast.visible:
		_toast.queue_redraw()
	if _overlay_on:
		_overlay_t += delta
		if _overlay_t >= 0.12:
			_overlay_t = 0.0
			_sync_overlay_now()
	if _fps_visible:
		_fps_label.text = "FPS %d · dc %d" % [int(Engine.get_frames_per_second()),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]


# ---------------------------------------------------------------- interactions
func _on_left_row_hover(i: int) -> void:
	show_tooltip(LEFT_LABELS[i], UILayout.row_left_label_rect(i))


func _on_right_row_hover(i: int) -> void:
	show_tooltip(RIGHT_LABELS[i], UILayout.row_right_label_rect(i))


func _on_row_unhover() -> void:
	hide_tooltip()


func _on_left_row_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if i == 0 or i == 1:
			show_toast("气血 / 魔法上限由体质与魔力决定，升级后自动回满")


func _on_right_row_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if i == 5:
			open_add_point()


func _on_alloc_pressed(i: int, dir: int) -> void:
	if not _panel_open or add_dialog.is_open() or reset_dialog.is_open() or info_dialog.is_open():
		return
	if dir > 0:
		if state.add_point(i):
			_fx.burst(Vector2(UILayout.ALLOC_PLUS_X, UILayout.ROW_Y[i]), 6, Color(0.55, 0.95, 1.0), 50.0)
	else:
		if state.remove_point(i):
			pass
	_after_point_change()


func _after_point_change() -> void:
	_sync_overlay_now()


func _on_scheme_slot(slot: int) -> void:
	if not _panel_open or _any_dialog_open():
		return
	if state.switch_slot(slot):
		var s: Dictionary = state.scheme_by_id(state.active_scheme_id)
		show_toast("已切换加点方案 %d：%s（每 10 点潜力）" % [slot, s["label"]])
		if add_dialog.is_open():
			add_dialog.select_pie(slot)
		_fx.burst(_scheme_btns[slot].position + _scheme_btns[slot].size * 0.5, 12, Color(0.55, 0.95, 1.0), 90.0)


func _on_cycle_title() -> void:
	if not _panel_open or _any_dialog_open():
		return
	_title_cycle_idx = (_title_cycle_idx + 1) % TITLE_CYCLE.size()
	state.title = TITLE_CYCLE[_title_cycle_idx]
	state.changed.emit()
	show_toast("称谓已更换为「%s」" % state.title)


func _on_scheme_applied(id: String) -> void:
	var s: Dictionary = state.scheme_by_id(id)
	show_toast("已应用加点方案：%s" % s["label"])
	_fx.burst(Vector2(640, 360), 18, Color(1.0, 0.88, 0.52), 120.0)
	_sync_overlay_now()


func _on_reset_confirmed() -> void:
	var n: int = state.reset_allocated()
	if n > 0:
		show_toast("已重置属性：返还潜力 %d 点" % n)
		_fx.burst(_reset_btn.position + _reset_btn.size * 0.5, 20, Color(1.0, 0.88, 0.52), 130.0)
	else:
		show_toast("当前没有已分配的潜力点")
	refresh()


# ---------------------------------------------------------------- public actions
func open_add_point(tab: String = AddPointDialog.TAB_REC) -> bool:
	if not _panel_open or _any_dialog_open():
		return false
	hide_tooltip()
	add_dialog.open(tab)
	_sync_overlay_now()
	return true


func request_reset() -> bool:
	if not _panel_open or _any_dialog_open():
		return false
	hide_tooltip()
	reset_dialog.open(state.allocated_total())
	_sync_overlay_now()
	return true


func level_up() -> bool:
	if not _panel_open or _any_dialog_open():
		return false
	var res: Dictionary = state.level_up()
	show_toast("升级！Lv.%d → Lv.%d · 全属性 +1 · 潜力 +5" % [int(res["before"]), int(res["after"])])
	_fx.burst(_level_label.position + _level_label.size * 0.5, 26, Color(1.0, 0.88, 0.52), 150.0)
	_fx.burst(_lvl_btn.position + _lvl_btn.size * 0.5, 10, Color(0.6, 0.95, 1.0), 80.0)
	_level_label.modulate = Color(1.3, 1.0, 0.55)
	var tw := create_tween()
	tw.tween_property(_level_label, "modulate", Color.WHITE, 0.5)
	return true


func use_vigor(cost: int = 10) -> bool:
	if not _panel_open or _any_dialog_open():
		return false
	var left: int = state.use_vigor(cost)
	if left < 0:
		show_toast("活力不足，无法使用")
		return false
	show_toast("使用活力 -%d：炼成灵茶 ×1（剩余活力 %d）" % [cost, left])
	_fx.burst(_use_btn.position + _use_btn.size * 0.5, 10, Color(1.0, 0.7, 0.95), 80.0)
	return true


func toggle_detail_card() -> void:
	_detail_open = not _detail_open
	_detail_proxy.visible = _detail_open
	_detail_proxy.queue_redraw()
	_sync_overlay_now()


func is_detail_card_open() -> bool:
	return _detail_open


func close_panel() -> void:
	if not _panel_open or _closing:
		return
	if _any_dialog_open():
		close_top_dialog()
		return
	hide_tooltip()
	_closing = true
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_stage, "scale", Vector2(0.94, 0.94), 0.17)
	tw.tween_property(_stage, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(_after_close)


func _after_close() -> void:
	_closing = false
	_panel_open = false
	_stage.visible = false
	_stage.scale = Vector2.ONE
	_stage.modulate.a = 1.0
	_reopen_root.visible = true
	_reopen_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_reopen_root, "modulate:a", 1.0, 0.15)
	close_panel_now_for_test()
	panel_closed.emit()


func close_panel_now_for_test() -> void:
	pass


func open_panel(instant: bool = false) -> void:
	if _panel_open and _stage.visible:
		return
	_panel_open = true
	_stage.visible = true
	_reopen_root.visible = false
	if instant:
		_stage.modulate.a = 1.0
		_stage.scale = Vector2.ONE
	else:
		_stage.modulate.a = 0.0
		_stage.scale = Vector2(0.965, 0.965)
		var tw := create_tween().set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_stage, "modulate:a", 1.0, 0.2)
		tw.tween_property(_stage, "scale", Vector2.ONE, 0.2)
	panel_opened.emit()
	_sync_overlay_now()


func is_panel_open() -> bool:
	return _panel_open


func is_stage_settled() -> bool:
	return _panel_open and _stage.visible and absf(_stage.modulate.a - 1.0) < 0.02 and _stage.scale.distance_to(Vector2.ONE) < 0.01


func _any_dialog_open() -> bool:
	return add_dialog.is_open() or reset_dialog.is_open() or info_dialog.is_open()


func close_top_dialog() -> bool:
	if add_dialog.is_open():
		add_dialog.cancel()
		return true
	if reset_dialog.is_open():
		reset_dialog.cancel()
		return true
	if info_dialog.is_open():
		info_dialog.close()
		return true
	return false


# ---------------------------------------------------------------- info dialogs
func _open_info_rank() -> void:
	if not _panel_open or _any_dialog_open():
		return
	info_dialog.open_info("官 职", [
		"当前官职：%s" % state.rank,
		"名誉：%d" % state.fame,
		"#每日俸禄：铜币 12,000 · 经验 8,000",
		"名誉通过日常活动与竞技获得，",
		"官职晋升后可领取更丰厚的俸禄。",
		"（演示占位内容，原创文案）",
	])


func _open_info_shop() -> void:
	if not _panel_open or _any_dialog_open():
		return
	info_dialog.open_info("外观商城", [
		"在售时装：云汐礼服 / 星羽轻纱 / 青岚校服",
		"在售坐骑：云朵小灵 / 灵汐纸鸢",
		"#当前穿戴：云汐礼服（时装）",
		"试穿与购买为演示占位，不扣货币。",
	], Color("8fe9f4"))


func _open_info_fashion() -> void:
	if not _panel_open or _any_dialog_open():
		return
	info_dialog.open_info("时 装", [
		"当前时装：云汐礼服",
		"效果：气血上限 +120 · 速度 +6（演示数值）",
		"可在「外观商城」更换其他时装。",
	], Color("ffd76a"))


func _open_info_gift() -> void:
	if not _panel_open or _any_dialog_open():
		return
	info_dialog.open_info("升级好礼", [
		"达到 95 级可领取：",
		"#云璃礼盒 ×1（宝石 / 强化材料）",
		"当前等级：%d 级" % state.level,
		"点击右侧「升级」可模拟升 1 级：",
		"全属性 +1，并获得 5 点潜力。",
	], Color("9be8ff"))


func _open_info_help() -> void:
	if not _panel_open or _any_dialog_open():
		return
	info_dialog.open_info("操作说明", [
		"F1 对齐检查 · F3 帧率 · Esc 关闭 / 返回",
		"P 加点方案 · R 重置属性 · L 升级 · U 使用活力",
		"点击「潜力」行或「↑」↑ 可查看加点方案 / 明细",
		"加点方案内：1/2/3 切换页签，Enter 确认",
		"悬停任意属性名可查看说明提示",
	])


# ---------------------------------------------------------------- tooltip
func show_tooltip(key: String, anchor: Rect2) -> void:
	var text: String = state.tooltip_for(key)
	if text == "":
		return
	_tip_text = text
	var f := ThemeKit.body_font()
	var fs := 22
	var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var box := Vector2(tw + 32.0, 42.0)
	var x: float = clampf(anchor.position.x - 6.0, 8.0, 1280.0 - box.x - 8.0)
	var y: float = anchor.position.y - 46.0
	if y < 70.0:
		y = anchor.position.y + anchor.size.y + 8.0
	_tip_box = Rect2(Vector2(x, y), box)
	_tooltip.visible = true
	if _tip_tween != null and _tip_tween.is_valid():
		_tip_tween.kill()
	_tip_alpha = 0.25
	_tip_tween = create_tween()
	_tip_tween.tween_method(_set_tip_alpha, 0.25, 1.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tooltip.queue_redraw()


func hide_tooltip() -> void:
	if _tip_tween != null and _tip_tween.is_valid():
		_tip_tween.kill()
	_tooltip.visible = false
	_tip_alpha = 0.0
	_tip_text = ""


func _set_tip_alpha(v: float) -> void:
	_tip_alpha = v
	_tooltip.queue_redraw()


func is_tooltip_visible() -> bool:
	return _tooltip.visible


func get_tooltip_content() -> String:
	return _tip_text


func _draw_tooltip(c: DrawProxy) -> void:
	if not _tooltip.visible:
		return
	var r := _tip_box
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.118, 0.204, 0.353, 0.95 * _tip_alpha)
	sb.border_color = Color(0.914, 0.769, 0.416, _tip_alpha)
	sb.set_border_width_all(2)
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	c.draw_style_box(sb, r)
	ThemeKit.draw_text_c(c, ThemeKit.body_font(), r.get_center() + Vector2(0, 1), _tip_text, 22,
		Color(0.96, 0.98, 1.0, _tip_alpha))


# ---------------------------------------------------------------- toast
func show_toast(text: String) -> void:
	_toast_text = text
	_toast.visible = true
	_toast_alpha = 0.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.queue_redraw()
	_toast_tween = create_tween()
	_toast_tween.tween_method(_set_toast_alpha, 0.0, 1.0, 0.12)
	_toast_tween.tween_interval(1.65)
	_toast_tween.tween_method(_set_toast_alpha, 1.0, 0.0, 0.25)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)


func _set_toast_alpha(v: float) -> void:
	_toast_alpha = v
	_toast.queue_redraw()


func is_toast_visible() -> bool:
	return _toast.visible and _toast_alpha > 0.01


func get_toast_text() -> String:
	return _toast_text


func _draw_toast(c: DrawProxy) -> void:
	var f := ThemeKit.body_font()
	var tw: float = f.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var box := Vector2(tw + 56.0, 40.0)
	var r := Rect2(640.0 - box.x * 0.5, 654.0, box.x, box.y)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.15, 0.29, 0.94 * _toast_alpha)
	sb.border_color = Color(0.914, 0.769, 0.416, 0.95 * _toast_alpha)
	sb.set_border_width_all(2)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	c.draw_style_box(sb, r)
	ThemeKit.draw_text_c(c, ThemeKit.bold_font(), r.get_center() + Vector2(0, 1), _toast_text, 22,
		Color(1.0, 0.96, 0.85, _toast_alpha))


# ---------------------------------------------------------------- keyboard
func handle_key(event: InputEvent) -> bool:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return false
	var kc: int = event.keycode
	if kc == KEY_F1:
		set_align_overlay_visible(not _overlay_on)
		return true
	if kc == KEY_F3:
		_fps_visible = not _fps_visible
		_fps_label.visible = _fps_visible
		return true
	if add_dialog.is_open():
		if kc == KEY_ESCAPE:
			add_dialog.cancel()
		elif kc == KEY_TAB:
			var order := [AddPointDialog.TAB_REC, AddPointDialog.TAB_OTH, AddPointDialog.TAB_CUS]
			var idx: int = order.find(add_dialog.active_tab)
			idx = (idx + (-1 if event.shift_pressed else 1) + order.size()) % order.size()
			add_dialog.switch_tab(order[idx])
		elif kc == KEY_1:
			add_dialog.switch_tab(AddPointDialog.TAB_REC)
		elif kc == KEY_2:
			add_dialog.switch_tab(AddPointDialog.TAB_OTH)
		elif kc == KEY_3:
			add_dialog.switch_tab(AddPointDialog.TAB_CUS)
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
			add_dialog.confirm()
		return true
	if reset_dialog.is_open():
		if kc == KEY_ESCAPE:
			reset_dialog.cancel()
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
			reset_dialog.confirm_for_test()
		return true
	if info_dialog.is_open():
		if kc == KEY_ESCAPE or kc == KEY_ENTER or kc == KEY_KP_ENTER:
			info_dialog.close()
		return true
	if not _panel_open:
		if kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_P or kc == KEY_ESCAPE:
			open_panel()
		return true
	match kc:
		KEY_ESCAPE:
			close_panel()
			return true
		KEY_P, KEY_A:
			open_add_point()
			return true
		KEY_R:
			request_reset()
			return true
		KEY_L:
			level_up()
			return true
		KEY_U:
			use_vigor()
			return true
		KEY_TAB:
			toggle_detail_card()
			return true
	return false


# ---------------------------------------------------------------- F1 overlay
func set_align_overlay_visible(v: bool) -> void:
	_overlay_on = v
	overlay.visible = v
	if v:
		_sync_overlay_now()


func is_align_overlay_visible() -> bool:
	return _overlay_on


func _sync_overlay_now() -> void:
	if overlay == null:
		return
	overlay.set_entries(_collect_entries())


func _actual_rect(ctrl: Control) -> Rect2:
	if ctrl.has_meta("box"):
		return (ctrl.get_meta("box") as Control).get_global_rect()
	return ctrl.get_global_rect()


func _add_rect(e: Array, name: String, ctrl: Control) -> void:
	e.append({"name": name, "target": UILayout.rect(name), "actual": _actual_rect(ctrl), "counted": true})


func _add_circle(e: Array, name: String, ctrl: Control) -> void:
	var t := UILayout.circle_rect(name)
	var a := _actual_rect(ctrl)
	# anchor mode compares centres; keep the target box for the dashed outline
	e.append({"name": name, "target": t, "actual": Rect2(a.get_center() - t.size * 0.5, t.size), "anchor": true, "counted": true})


func _add_added(e: Array, name: String, r: Rect2) -> void:
	e.append({"name": name, "target": r, "actual": r, "counted": false, "added": true, "label": ADDED_LABEL})


func _collect_entries() -> Array:
	var e: Array = []
	# window + header + left stage
	_add_rect(e, "panel_frame", _frame)
	_add_rect(e, "title", _title_marker)
	_add_circle(e, "close", _close_btn)
	e.append({"name": "left_tag", "target": UILayout.rect("left_tag"), "actual": _actual_rect(_tag_btn), "counted": true})
	_add_circle(e, "red_emblem", _red_marker)
	_add_rect(e, "name_text", _name_label)
	_add_circle(e, "pencil", _pencil_marker)
	_add_rect(e, "level_text", _level_label)
	_add_circle(e, "bang", _bang_btn)
	_add_rect(e, "fashion_badge", _fashion)
	_add_circle(e, "help_circle", _help_btn)
	for i in range(3):
		_add_rect(e, "btn%d" % i, _scheme_btns[i])
	_add_circle(e, "emblem_circle", _emblem_marker)
	_add_rect(e, "clan_label", _clan_label)
	_add_rect(e, "clan_pill", _clan_pill)
	_add_rect(e, "title_label", _title_label)
	_add_rect(e, "title_pill", _title_pill)
	_add_circle(e, "refresh", _refresh_btn)
	# right panel
	_add_rect(e, "rank_pill", _rank_btn)
	_add_rect(e, "rank_value", _rank_value)
	_add_rect(e, "fame", _fame_label)
	_add_rect(e, "exp_label", _exp_label)
	_add_rect(e, "exp_bar", _exp_bar)
	_add_rect(e, "lvl_btn", _lvl_btn)
	_add_circle(e, "gift", _gift_btn)
	_add_rect(e, "vigor_label", _vigor_label)
	_add_rect(e, "vigor_bar", _vigor_bar)
	_add_rect(e, "use_btn", _use_btn)
	for i in range(6):
		var tic := UILayout.row_icon_rect(i)
		var aic := _actual_rect(_row_icons[i])
		e.append({"name": "icon_%d" % (i + 1), "target": tic, "actual": Rect2(aic.get_center() - tic.size * 0.5, tic.size), "anchor": true, "counted": true})
		e.append({"name": "lbl_l_%d" % (i + 1), "target": UILayout.row_left_label_rect(i), "actual": _actual_rect(_row_l_labels[i]), "counted": true, "label": false})
		e.append({"name": "val_l_%d" % (i + 1), "target": UILayout.row_left_value_rect(i), "actual": _actual_rect(_row_l_values[i]), "counted": true, "label": false})
		e.append({"name": "lbl_r_%d" % (i + 1), "target": UILayout.row_right_label_rect(i), "actual": _actual_rect(_row_r_labels[i]), "counted": true, "label": false})
		e.append({"name": "val_r_%d" % (i + 1), "target": UILayout.row_right_value_rect(i), "actual": _actual_rect(_row_r_values[i]), "counted": true, "label": false})
	_add_circle(e, "up_arrow", _up_arrow)
	_add_rect(e, "reset_btn", _reset_btn)
	# added interactive controls (excluded from the max deviation)
	_add_added(e, "sub_line", Rect2(181.7, 129.0, 300.0, 24.0))
	for i in range(5):
		if _alloc_plus[i].visible:
			_add_added(e, "alloc+_%d" % (i + 1), Rect2(_alloc_plus[i].position, _alloc_plus[i].size))
		if _alloc_minus[i].visible:
			_add_added(e, "alloc-_%d" % (i + 1), Rect2(_alloc_minus[i].position, _alloc_minus[i].size))
	if _detail_open:
		_add_added(e, "detail_card", Rect2(UILayout.DETAIL_CARD[0], UILayout.DETAIL_CARD[1], UILayout.DETAIL_CARD[2], UILayout.DETAIL_CARD[3]))
	# popup entries (only while the 加点方案 dialog is open)
	if add_dialog.is_open():
		for pe in add_dialog.get_popup_entries():
			var t := UILayout.rect(pe["name"]) if UILayout.RECTS.has(pe["name"]) else UILayout.circle_rect(pe["name"])
			e.append({"name": pe["name"], "target": t, "actual": pe["actual"], "anchor": bool(pe["anchor"]), "counted": true})
	return e


func get_align_report() -> Dictionary:
	overlay.set_entries(_collect_entries())
	return overlay.report()


# ---------------------------------------------------------------- drawing: chrome
func _draw_chrome(c: DrawProxy) -> void:
	# header strip (generated original art, 2560x120 -> 1280x60)
	var hdr := ThemeKit.ui_tex("header_strip")
	c.draw_texture_rect(hdr, Rect2(0, 0, 1280, 60), false)
	# calligraphy title on the measured title block
	var tr := UILayout.place("title")
	var tc := tr.get_center()
	var tf := ThemeKit.title_font()
	ThemeKit.draw_text_c(c, tf, tc + Vector2(2.5, 3.5), "人物属性", 42, Color(0.03, 0.10, 0.22, 0.72))
	ThemeKit.draw_text_c(c, tf, tc + Vector2(0, 0), "人物属性", 42, Color("fff7e2"), 6, Color("122b4c"))
	# soft gold underline sparkle under the title
	c.draw_line(Vector2(tr.position.x + 18, tr.end.y + 4), Vector2(tr.end.x - 18, tr.end.y + 4), Color(1.0, 0.9, 0.62, 0.35), 1.5)

	# watermark lotus behind the stats (low opacity)
	c.draw_texture_rect(ThemeKit.ui_tex("watermark_lotus"), Rect2(864, 250, 380, 420), false, Color(1, 1, 1, 0.16))
	# divider line between bars and stats
	c.draw_line(Vector2(UILayout.SPLIT_X + 6.0, UILayout.DIVIDER_Y), Vector2(1228.0, UILayout.DIVIDER_Y), Color(1, 1, 1, 0.32), 1.6)
	c.draw_line(Vector2(UILayout.SPLIT_X + 6.0, UILayout.DIVIDER_Y + 1.6), Vector2(1228.0, UILayout.DIVIDER_Y + 1.6), Color(0.25, 0.45, 0.72, 0.22), 1.2)
	# vertical split hairline (very soft) between stage and stats
	c.draw_line(Vector2(UILayout.SPLIT_X, 108.0), Vector2(UILayout.SPLIT_X, 668.0), Color(1, 1, 1, 0.14), 1.2)

	# corner ornaments on the navy frame (original cloud curls)
	_corner_curl(c, Vector2(28, 58), 1.0, 1.0)
	_corner_curl(c, Vector2(1250, 58), -1.0, 1.0)
	_corner_curl(c, Vector2(28, 704), 1.0, -1.0)
	_corner_curl(c, Vector2(1250, 704), -1.0, -1.0)

	# bottom-left scroll deco & bottom-right pavilion (generated original art)
	c.draw_texture_rect(ThemeKit.ui_tex("scroll_deco"), Rect2(-16, 598, 66, 116), false)
	c.draw_texture_rect(ThemeKit.ui_tex("pavilion"), Rect2(1150, 606, 128, 112), false)


func _corner_curl(c: DrawProxy, p: Vector2, sx: float, sy: float) -> void:
	var col := Color(1.0, 0.88, 0.58, 0.85)
	var col2 := Color(0.55, 0.78, 1.0, 0.55)
	c.draw_line(p, p + Vector2(46 * sx, 0), col, 3.0)
	c.draw_line(p, p + Vector2(0, 26 * sy), col, 3.0)
	c.draw_arc(p + Vector2(30 * sx, 12 * sy), 9.0, 0, TAU, 18, col2, 2.2, true)
	c.draw_circle(p + Vector2(46 * sx, 0), 2.6, col)
	c.draw_circle(p + Vector2(0, 26 * sy), 2.6, col)


# ---------------------------------------------------------------- drawing: left stage
func _draw_left_canvas(c: DrawProxy) -> void:
	# platform under the character: soft ellipse + rune ring
	var base := Vector2(304.0, 493.0)
	c.draw_set_transform(base, 0.0, Vector2(1.0, 0.26))
	c.draw_circle(Vector2.ZERO, 168.0, Color(0.12, 0.32, 0.62, 0.20))
	c.draw_arc(Vector2.ZERO, 168.0, 0, TAU, 56, Color(0.85, 0.95, 1.0, 0.55), 4.0, true)
	c.draw_arc(Vector2.ZERO, 128.0, 0, TAU, 48, Color(0.75, 0.9, 1.0, 0.30), 3.0, true)
	for i in range(12):
		var a: float = float(i) / 12.0 * TAU + _t * 0.15
		var q := Vector2(cos(a), sin(a)) * 150.0
		c.draw_circle(q, 5.0, Color(0.92, 0.98, 1.0, 0.55))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# red emblem (avatar seal) at the top of the stage
	var re := UILayout.place_circle("red_emblem")
	var rc := re.get_center()
	var rr: float = re.size.x * 0.5
	c.draw_circle(rc + Vector2(0, 1.5), rr + 1.0, Color(0.1, 0.2, 0.4, 0.35))
	c.draw_circle(rc, rr, Color("e9506b"))
	c.draw_circle(rc + Vector2(-rr * 0.22, -rr * 0.25), rr * 0.55, Color(1, 0.55, 0.62, 0.55))
	c.draw_arc(rc, rr - 1.5, 0, TAU, 32, Color("9c2c42"), 2.2, true)
	# cloud swirl glyph
	c.draw_arc(rc + Vector2(-rr * 0.18, rr * 0.05), rr * 0.3, PI * 0.2, PI * 1.7, 16, Color.WHITE, 2.6, true)
	c.draw_arc(rc + Vector2(rr * 0.2, -rr * 0.05), rr * 0.26, -PI * 0.2, PI * 1.3, 16, Color.WHITE, 2.6, true)
	c.draw_line(rc + Vector2(-rr * 0.42, rr * 0.38), rc + Vector2(rr * 0.42, rr * 0.38), Color.WHITE, 2.6, true)

	# pencil edit icon next to the name (decorative)
	var pc := UILayout.place_circle("pencil").get_center()
	c.draw_circle(pc, 14.5, Color("f2f8ff"))
	c.draw_arc(pc, 14.5, 0, TAU, 24, Color("5c8fd0"), 2.2, true)
	c.draw_line(pc + Vector2(-6, 6), pc + Vector2(5, -5), Color("3f70b0"), 4.0, true)
	c.draw_colored_polygon(PackedVector2Array([pc + Vector2(-8.5, 5.5), pc + Vector2(-2.5, 8.5), pc + Vector2(-9.5, 9.5)]), Color("3f70b0"))

	# round crest next to the scheme slots (original rosette + stars)
	var ec := UILayout.place_circle("emblem_circle").get_center()
	var er: float = UILayout.place_circle("emblem_circle").size.x * 0.5
	c.draw_circle(ec + Vector2(0, 1.5), er + 0.5, Color(0.1, 0.22, 0.42, 0.35))
	c.draw_circle(ec, er, Color("2f5fa8"))
	c.draw_circle(ec + Vector2(-er * 0.2, -er * 0.22), er * 0.62, Color("5c94dc"))
	c.draw_arc(ec, er - 1.6, 0, TAU, 32, Color("cfe6ff"), 2.2, true)
	for i in range(8):
		var a2: float = float(i) / 8.0 * TAU
		c.draw_line(ec + Vector2(cos(a2), sin(a2)) * er * 0.36, ec + Vector2(cos(a2), sin(a2)) * er * 0.78, Color(0.9, 0.97, 1.0, 0.8), 2.4, true)
	c.draw_circle(ec, er * 0.26, Color("eaf6ff"))
	# three stars under the crest
	for i in range(3):
		var sp := ec + Vector2(-16.0 + i * 16.0, er + 8.0 - (2.0 if i == 1 else 0.0))
		_star4(c, sp, 6.0 if i == 1 else 4.8, Color("ffd76a"), Color("8a5a16"))


func _star4(c: DrawProxy, p: Vector2, r: float, col: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(8):
		var ang: float = -PI * 0.5 + float(i) * PI * 0.25
		var rr: float = r if i % 2 == 0 else r * 0.42
		pts.append(p + Vector2(cos(ang), sin(ang)) * rr)
	c.draw_colored_polygon(pts, col)
	c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[6], pts[7], pts[0]]), edge, 1.2, true)


func _draw_detail_card(c: DrawProxy) -> void:
	var r := Rect2(Vector2.ZERO, _detail_proxy.size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.16, 0.31, 0.90)
	sb.border_color = Color(0.914, 0.769, 0.416, 0.85)
	sb.set_border_width_all(1.5)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	c.draw_style_box(sb, r)
	var s: Dictionary = state.active_scheme()
	ThemeKit.draw_text_c(c, ThemeKit.bold_font(), Vector2(r.size.x * 0.5, 20.0),
		"当前加点方案：%s（方案 %d）" % [s["label"], state.active_slot], 20, Color("ffe08a"))
	ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(r.size.x * 0.5, 46.0),
		"已分配潜力 %d · 剩余潜力 %d · %s" % [state.allocated_total(), state.potential, state.ratio_preview(s["ratios"])], 17, Color("e8f3ff"))
	ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(r.size.x * 0.5, 72.0),
		"升级 +5 潜力 · 方案每 10 点自动按比例分配", 16, Color(0.8, 0.9, 1.0, 0.8))


# ---------------------------------------------------------------- inner widgets
class TagPlaque extends Control:
	# 外观商城 vertical plaque hanging on the left edge + tassel.
	signal pressed
	var _hovered: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			pressed.emit()
			accept_event()

	func click_for_test() -> void:
		pressed.emit()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var top := Color("f6fbff") if not _hovered else Color("ffffff")
		var bot := Color("a9c9ec") if not _hovered else Color("c4dcf6")
		# plaque bands (vertical gradient) with gold rim
		var bands := 16
		for i in range(bands):
			var t: float = float(i) / float(bands - 1)
			var y0: float = 3.0 + (h - 6.0) * float(i) / float(bands)
			draw_rect(Rect2(4.0, y0, w - 8.0, (h - 6.0) / bands + 0.8), top.lerp(bot, t))
		draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), Color("e2bd68"), false, 3.5)
		draw_rect(Rect2(7.0, 8.0, w - 14.0, h - 16.0), Color(1, 1, 1, 0.55), false, 1.2)
		# top ornament + bottom cap
		draw_circle(Vector2(w * 0.5, 0.0), 6.0, Color("e2bd68"))
		draw_circle(Vector2(w * 0.5, 0.0), 3.0, Color("ff8f7a"))
		_diamond(Vector2(w * 0.5, h - 8.0), 7.0, Color("e2bd68"))
		# vertical text
		var chars := ["外", "观", "商", "城"]
		for i in range(4):
			var cy: float = 24.0 + float(i) * 33.0
			ThemeKit.draw_text_c(self, ThemeKit.bold_font(), Vector2(w * 0.5, cy), chars[i], 25, Color("2f5f9f"))
		# hanging cord + bead + tassel below the plaque
		var cx: float = w * 0.5
		draw_line(Vector2(cx, h + 2.0), Vector2(cx, h + 22.0), Color("c8404a"), 4.0, true)
		draw_circle(Vector2(cx, h + 28.0), 7.0, Color("e2bd68"))
		draw_arc(Vector2(cx, h + 28.0), 7.0, 0, TAU, 16, Color("8a5a16"), 1.8, true)
		for i in range(5):
			var x: float = cx - 8.0 + float(i) * 4.0
			draw_line(Vector2(cx, h + 35.0), Vector2(x, h + 62.0), Color("d9535b"), 3.0, true)
		draw_circle(Vector2(cx, h + 36.0), 3.5, Color("f6cf55"))

	func _diamond(c: Vector2, r: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


class FashionBadge extends Control:
	# gold 时装 badge over the character stage.
	signal pressed
	var _hovered: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			pressed.emit()
			accept_event()

	func click_for_test() -> void:
		pressed.emit()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 24.0)
		var r: float = 21.0
		draw_circle(c + Vector2(0, 2), r + 1.5, Color(0.1, 0.2, 0.4, 0.35))
		_badge_circle(self, c, r, Color("ffe58a") if _hovered else Color("f6cf55"), Color("d99a2c"))
		draw_arc(c, r - 1.5, 0, TAU, 28, Color("8a5a16"), 2.2, true)
		draw_arc(c, r - 4.5, 0, TAU, 28, Color(1, 0.96, 0.78, 0.85), 1.6, true)
		# dress glyph
		draw_colored_polygon(PackedVector2Array([c + Vector2(-10, 11), c + Vector2(-4, -9), c + Vector2(4, -9), c + Vector2(10, 11)]), Color("8a4f12"))
		draw_rect(Rect2(c.x - 5.0, c.y - 13.0, 10.0, 5.0), Color("8a4f12"))
		draw_line(c + Vector2(0, -8), c + Vector2(0, 10), Color("ffe9a8"), 2.0)
		# label
		ThemeKit.draw_text_c(self, ThemeKit.bold_font(), Vector2(size.x * 0.5, 62.0), "时装", 22, Color("ffe08a"), 4, Color("6b3c08"))

	func _badge_circle(ci: CanvasItem, c: Vector2, r: float, top: Color, bottom: Color) -> void:
		var steps := 12
		for i in range(steps):
			var y0: float = c.y - r + 2.0 * r * float(i) / float(steps)
			var ym: float = y0 + r / float(steps)
			var dy: float = ym - c.y
			if absf(dy) >= r:
				continue
			var half: float = sqrt(maxf(0.0, r * r - dy * dy))
			ci.draw_rect(Rect2(c.x - half, y0, half * 2.0, 2.0 * r / float(steps) + 0.6), top.lerp(bottom, float(i) / float(steps)))
