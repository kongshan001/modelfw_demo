extends Node2D
## 《拾烬行》playable vertical slice (T-20261128-003).
## 1080x2400 portrait design, canvas_items stretch (720x1600 is an exact 2/3 scale).
## Battle rules live in battle_sim.gd; this file owns view, HUD, title/result and input.
##
## Evidence hooks used by tools/: set_capture_mode(), debug_start(),
## debug_advance(), debug_prepare_timeout_defeat(), get_ui_snapshot(), audit_layout().

const SimScript = preload("res://scripts/battle_sim.gd")

const W := 1080.0
const H := 2400.0
const FONT_BOLD := preload("res://assets/fonts/NotoSansSC-Bold.otf")
const FONT_SANS := preload("res://assets/fonts/NotoSansSC-Regular.otf")
const FONT_SERIF := preload("res://assets/fonts/NotoSerifSC-Black.otf")

const INK := Color("0a0c0f")
const PAPER := Color("e9dfc8")
const PAPER_HI := Color("f8f1e0")
const AMBER := Color("f2a33c")
const AMBER_HI := Color("ffc970")
const MINT := Color("7fe6c3")
const VERMILION := Color("d0432b")
const RED := Color("e65b4a")
const DIM := Color("8c8578")

const VFX_ADD := preload("res://assets/materials/vfx_additive.tres")
const VFX_MIX := preload("res://assets/materials/ui_mix.tres")

const VFX_DEFS := {
	"sword_arc": {"fps": 24.0, "add": true},
	"talisman_fire": {"fps": 20.0, "add": true},
	"heal_petals": {"fps": 16.0, "add": true},
	"shield_hex": {"fps": 20.0, "add": true},
	"hit_spark": {"fps": 30.0, "add": true},
	"death_ember": {"fps": 20.0, "add": true},
	"warn_circle": {"fps": 10.0, "add": false},
	"fuse_pulse": {"fps": 12.0, "add": false},
}


class MiniBar:
	extends Control
	var frame_tex: Texture2D
	var fill_tex: Texture2D
	var shield_tex: Texture2D
	var ratio := 1.0
	var shield_on := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(frame: Texture2D, fill: Texture2D, shield: Texture2D = null) -> void:
		frame_tex = frame
		fill_tex = fill
		shield_tex = shield
		queue_redraw()

	func set_ratio(v: float, on_shield: bool = false) -> void:
		if absf(v - ratio) > 0.0005 or on_shield != shield_on:
			ratio = clampf(v, 0.0, 1.0)
			shield_on = on_shield
			queue_redraw()

	func _draw() -> void:
		if frame_tex == null:
			return
		draw_texture_rect(frame_tex, Rect2(Vector2.ZERO, size), false)
		if fill_tex != null and ratio > 0.0:
			var inner_w := maxf(1.0, size.x - 12.0)
			var inner_h := maxf(1.0, size.y - 6.0)
			var src := Rect2(0.0, 0.0, fill_tex.get_width() * ratio, fill_tex.get_height())
			draw_texture_rect_region(fill_tex, Rect2(Vector2(6.0, 3.0), Vector2(inner_w * ratio, inner_h)), src)
		if shield_on and shield_tex != null:
			draw_texture_rect(shield_tex, Rect2(Vector2.ZERO, size), false)


class CdRing:
	extends Control
	var ratio := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_ratio(v: float) -> void:
		if absf(v - ratio) > 0.002:
			ratio = v
			queue_redraw()

	func _draw() -> void:
		if ratio <= 0.002:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 4.0
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * ratio, 36, Color(1.0, 0.48, 0.2, 0.9), 4.0, true)


const ALLY_KEYS := ["shen", "cen", "sang"]

var sim
var ui_text: Dictionary = {}
var battle_regions: Dictionary = {}
var atlas_tex: Texture2D
var tex_cache: Dictionary = {}
var radial_tex: Texture2D

var screen := "title"
var capture_mode := false
var focus_paused := false
var result_open := false
var trust_auto_restart := 0.0
var run_index := 0
var best_time := 0.0
var ambient := 0.0
var toast_t := 0.0

var world: Node2D
var bg_root: Node2D
var ground_root: Node2D
var units_root: Node2D
var fx_root: Node2D
var float_root: Node2D
var ui_layer: CanvasLayer
var hud: Control

var unit_views: Dictionary = {}
var card_views: Dictionary = {}
var button_views: Dictionary = {}
var report_lines: Array = []

var vfx_pool: Dictionary = {}
var vfx_active: Array = []
var float_pool: Array = []
var projectile_pool: Array = []
var embers: Array = []
var reticle: Sprite2D
var boss_group: Control
var boss_bar: MiniBar
var boss_name_label: Label

var timer_bar: MiniBar
var timer_label: Label
var report_latest: Label
var report_prev: Label
var wave_label: Label
var toast_label: Label
var hint_label: Label
var fps_label: Label
var shake_t := 0.0
var shake_strength := 0.0

var title_layer: Control
var title_best: Label
var result_layer: Control
var result_icon: TextureRect
var result_title: Label
var result_big: Label
var result_sub: Label
var result_surv: Label
var trust_countdown_label: Label
var trust_cancel_label: Label
var next_locked_btn: TextureButton


func _ready() -> void:
	_load_manifest()
	radial_tex = _make_radial_texture()
	_build_world()
	sim = SimScript.new()
	ui_text = sim.ui
	_build_hud()
	_build_title()
	_build_result()
	_load_best()
	_refresh_ui()
	_show_title()


func _load_manifest() -> void:
	var text := FileAccess.get_file_as_string("res://assets/art/atlas/manifest.json")
	var m = JSON.parse_string(text)
	if m is Dictionary and m.has("atlases"):
		battle_regions = m["atlases"]["battle"]["regions"]
	atlas_tex = load("res://assets/art/atlas/atlas_battle_2048.png")


func _process(delta: float) -> void:
	if capture_mode:
		return
	ambient += delta
	_update_embers()
	if screen == "battle":
		if not focus_paused:
			sim.tick(delta)
		_process_events()
		_tick_view(delta)
		_refresh_ui()
		if sim.is_settled() and not result_open:
			_open_result()
	if result_open and not focus_paused:
		_tick_result(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focus_paused = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focus_paused = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		fps_label.visible = not fps_label.visible


# ---------------------------------------------------------------------------
# capture / debug API
# ---------------------------------------------------------------------------
func set_capture_mode(v: bool) -> void:
	capture_mode = v
	Engine.max_fps = 0


func advance_capture(dt: float) -> void:
	ambient += dt
	_update_embers()
	if screen == "battle":
		sim.tick(dt)
		_process_events()
		_tick_view(dt)
		_refresh_ui()
		if sim.is_settled() and not result_open:
			_open_result()
	if result_open:
		_tick_result(dt)


func debug_advance(seconds: float, step: float = 1.0 / 60.0) -> void:
	var left := seconds
	var guard := 0
	while left > 0.0001 and guard < 200000:
		var s := minf(step, left)
		advance_capture(s)
		left -= s
		guard += 1


func debug_start(seed_override: int = -1) -> void:
	screen = "battle"
	title_layer.visible = false
	hud.visible = true
	units_root.visible = true
	ground_root.visible = true
	fx_root.visible = true
	float_root.visible = true
	result_layer.visible = false
	result_open = false
	trust_auto_restart = 0.0
	_start_run(seed_override)


func debug_prepare_timeout_defeat() -> void:
	debug_start(424242)
	sim.set_trust(false)
	sim.set_auto(false)
	sim.set_speed(2.0)
	debug_advance(28.0, 1.0 / 15.0)
	sim.set_speed(1.0)
	if int(sim.alive_enemy_count()) == 0:
		sim.debug_spawn_enemy("gray_nightmare", 540.0, 1100.0)
	sim.debug_set_time(sim.time_limit - 0.35)
	debug_advance(0.6, 1.0 / 30.0)


func get_ui_snapshot() -> Dictionary:
	var cards := []
	for key in ALLY_KEYS:
		var cv: Dictionary = card_views[key]
		var u: Dictionary = sim.get_ally(key)
		cards.append({
			"key": key,
			"name": (cv["name"] as Label).text,
			"hp_ratio": float(u["hp"]) / float(u["max_hp"]) if not u.is_empty() else 0.0,
			"cd_text": (cv["cd_text"] as Label).text,
			"dead": not bool(u["alive"]) if not u.is_empty() else true,
			"captain_seal": (cv["seal"] as TextureRect).visible,
		})
	var boss_visible: bool = boss_group.visible
	return {
		"screen": screen, "result_open": result_open,
		"auto_on": bool(sim.auto_on), "trust_on": bool(sim.trust_on), "speed": float(sim.speed),
		"timer_text": timer_label.text,
		"time": float(sim.time), "time_limit": float(sim.time_limit),
		"cards": cards,
		"boss_bar_visible": boss_visible,
		"boss_alive": bool(sim.boss_alive()),
		"report_latest": report_latest.text,
		"title_visible": title_layer.visible,
		"hud_visible": hud.visible,
		"result_visible": result_layer.visible,
		"result_title": result_title.text,
		"result_big": result_big.text,
		"result_sub": result_sub.text,
		"result_surv": result_surv.text,
		"trust_countdown_visible": result_open and trust_countdown_label.visible,
		"next_locked_visible": result_layer.visible and next_locked_btn.visible,
		"trust_button_text": (button_views["trust"]["label"] as Label).text,
		"auto_button_text": (button_views["auto"]["label"] as Label).text,
		"speed_button_text": (button_views["speed"]["label"] as Label).text,
		"boss_name_text": boss_name_label.text,
		"layout": audit_layout(),
	}


func list_text_overflow() -> Array:
	var out: Array = []
	for root in [hud, title_layer, result_layer]:
		if root != null and (root as Control).visible:
			_collect_overflow(root, out)
	return out


func _collect_overflow(node: Node, out: Array) -> void:
	if node is Label:
		var l := node as Label
		if l.visible and l.size.x > 1.0 and l.text != "" and l.autowrap_mode == TextServer.AUTOWRAP_OFF and bool(l.get_meta("fixed_width", false)):
			var font: Font = l.get_theme_font("font")
			var fs: int = l.get_theme_font_size("font_size")
			if font != null:
				var tw := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				if tw > l.size.x + 3.0:
					out.append({"path": str(l.get_path()), "text": l.text,
						"size": [l.size.x, l.size.y], "need": tw})
	for ch in node.get_children():
		_collect_overflow(ch, out)


func audit_layout() -> Dictionary:
	var acc := {
		"out_of_bounds": 0, "text_overflow": 0,
		"min_button": Vector2(9999, 9999), "max_point": Vector2.ZERO,
	}
	var roots: Array = [hud, title_layer, result_layer]
	for root in roots:
		if root == null or not (root as Control).visible:
			continue
		_audit_node(root, acc)
	if acc["min_button"].x > 9000:
		acc["min_button"] = Vector2.ZERO
	return {
		"out_of_bounds": acc["out_of_bounds"],
		"text_overflow": acc["text_overflow"],
		"min_button": [acc["min_button"].x, acc["min_button"].y],
		"max_point": [acc["max_point"].x, acc["max_point"].y],
	}


func _audit_node(node: Node, acc: Dictionary) -> void:
	var c := node as Control
	if c != null and c.visible:
		var r := c.get_global_rect()
		acc["max_point"] = Vector2(maxf(acc["max_point"].x, r.end.x), maxf(acc["max_point"].y, r.end.y))
		if r.position.x < -0.5 or r.position.y < -0.5 or r.end.x > W + 0.5 or r.end.y > H + 0.5:
			acc["out_of_bounds"] = int(acc["out_of_bounds"]) + 1
		if node is BaseButton:
			var b := node as BaseButton
			if not b.disabled and b.size.x > 0.0 and b.size.y > 0.0:
				acc["min_button"] = Vector2(
					minf(acc["min_button"].x, b.size.x),
					minf(acc["min_button"].y, b.size.y))
		if node is Label:
			var l := node as Label
			if l.size.x > 1.0 and l.text != "" and l.autowrap_mode == TextServer.AUTOWRAP_OFF and bool(l.get_meta("fixed_width", false)):
				var font: Font = l.get_theme_font("font")
				var fs: int = l.get_theme_font_size("font_size")
				if font != null:
					var tw := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
					if tw > l.size.x + 3.0:
						acc["text_overflow"] = int(acc["text_overflow"]) + 1
	for ch in node.get_children():
		_audit_node(ch, acc)


# ---------------------------------------------------------------------------
# run / flow
# ---------------------------------------------------------------------------
func _show_title() -> void:
	screen = "title"
	result_open = false
	hud.visible = false
	title_layer.visible = true
	result_layer.visible = false
	units_root.visible = false
	ground_root.visible = false
	fx_root.visible = false
	float_root.visible = false
	sim.running = false
	trust_auto_restart = 0.0
	world.position = Vector2.ZERO
	shake_t = 0.0
	_update_title_best()


func _on_title_enter() -> void:
	sim.set_auto(true)
	sim.set_trust(false)
	sim.set_speed(1.0)
	debug_start(-1)


func _start_run(seed_override: int = -1) -> void:
	if seed_override >= 0:
		sim.seed_value = seed_override
	else:
		run_index += 1
		sim.seed_value = int(sim.stage.get("seed", 20261128)) + run_index * 17
	sim.reset()
	_clear_battle_view()
	_build_ally_views()
	_push_report("report_wave", [1])
	_show_toast(ui_text.get("hint_manual", ""), 1.2)
	result_open = false
	result_layer.visible = false
	trust_auto_restart = 0.0
	sim.running = true
	_refresh_ui()


func _open_result() -> void:
	if result_open:
		return
	result_open = true
	var win: bool = sim.result == "victory"
	result_layer.visible = true
	result_icon.texture = _tex("res://assets/art/ui/icons/%s.png" % ("victory" if win else "defeat"))
	if win:
		result_title.text = ui_text.get("victory_title", "炉火不熄")
		result_title.add_theme_color_override("font_color", PAPER_HI)
		var t := _fmt_time(sim.time)
		result_big.text = _fmt("result_clear", [t])
		result_big.add_theme_color_override("font_color", AMBER_HI)
		var is_new: bool = best_time <= 0.0 or float(sim.time) < best_time
		if is_new:
			best_time = sim.time
			_save_best()
			result_sub.text = _fmt("new_best", [_fmt_time(best_time)])
			result_sub.add_theme_color_override("font_color", AMBER_HI)
		else:
			result_sub.text = _fmt("best_time", [_fmt_time(best_time)])
			result_sub.add_theme_color_override("font_color", PAPER)
		result_surv.text = _fmt("survivors", [sim.alive_ally_count()])
		_push_report("report_victory", [])
		if is_new:
			_push_report("report_best", [_fmt_time(best_time)])
		if sim.trust_on:
			trust_auto_restart = 3.0
			trust_countdown_label.visible = true
			trust_cancel_label.visible = true
		else:
			trust_auto_restart = 0.0
			trust_countdown_label.visible = false
			trust_cancel_label.visible = false
	else:
		result_title.text = ui_text.get("defeat_title", "灯火黯灭")
		result_title.add_theme_color_override("font_color", Color("e8b4a6"))
		var reason := "defeat_wipe" if sim.result_reason == "wipe" else "defeat_timeout"
		result_big.text = ui_text.get(reason, "")
		result_big.add_theme_color_override("font_color", RED)
		result_sub.text = ui_text.get("defeat_hint", "")
		result_sub.add_theme_color_override("font_color", PAPER)
		result_surv.text = ""
		trust_countdown_label.visible = false
		trust_cancel_label.visible = false
		trust_auto_restart = 0.0
		_push_report("report_defeat", [])
	_refresh_ui()


func _tick_result(dt: float) -> void:
	if trust_auto_restart <= 0.0:
		return
	trust_auto_restart -= dt
	var secs := int(ceil(maxf(0.0, trust_auto_restart)))
	trust_countdown_label.text = _fmt("trust_countdown", [secs])
	if trust_auto_restart <= 0.0:
		trust_auto_restart = 0.0
		_on_retry_pressed()


func _on_retry_pressed() -> void:
	if screen != "battle":
		return
	result_open = false
	result_layer.visible = false
	trust_auto_restart = 0.0
	_start_run(-1)


func _on_home_pressed() -> void:
	_show_title()


func _on_back_pressed() -> void:
	_show_title()


func _on_trust_pressed() -> void:
	var on := not bool(sim.trust_on)
	sim.set_trust(on)
	if on:
		_push_report("report_trust_on", [])
		_show_toast(ui_text.get("hint_trust", ""), 1.2)
	else:
		_push_report("report_trust_off", [])
	_refresh_ui()


func _on_auto_pressed() -> void:
	if bool(sim.trust_on):
		sim.set_trust(false)
		sim.set_auto(false)
		_push_report("report_trust_off", [])
		_show_toast(ui_text.get("toast_trust_off", ""), 1.4)
	else:
		sim.set_auto(not bool(sim.auto_on))
		_push_report("report_auto_on" if sim.auto_on else "report_auto_off", [])
	_refresh_ui()


func _on_speed_pressed() -> void:
	sim.set_speed(2.0 if sim.speed < 1.5 else 1.0)
	_refresh_ui()


func _on_card_pressed(key: String) -> void:
	var cv: Dictionary = card_views[key]
	var u: Dictionary = sim.get_ally(key)
	if u.is_empty() or not u["alive"]:
		_show_toast(ui_text.get("toast_down", ""), 1.2)
		_shake_card(cv)
		return
	if bool(sim.trust_on):
		_show_toast(ui_text.get("toast_trust", ""), 1.4)
		_pulse_card(cv)
		return
	if bool(sim.auto_on):
		_show_toast(ui_text.get("toast_auto", ""), 1.4)
		_pulse_card(cv)
		return
	var rc := int(sim.cast_skill(key))
	match rc:
		0:
			_pulse_card(cv)
		1:
			_show_toast(ui_text.get("toast_target", ""), 1.2)
			_shake_card(cv)
		2:
			_show_toast(ui_text.get("toast_cd", ""), 1.2)
			_shake_card(cv)
		3:
			_show_toast(ui_text.get("toast_down", ""), 1.2)
			_shake_card(cv)
		_:
			_show_toast(ui_text.get("toast_auto", ""), 1.4)
	_refresh_ui()


func _pulse_card(cv: Dictionary) -> void:
	var c: Control = cv["root"]
	c.pivot_offset = c.size * 0.5
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(1.04, 1.04), 0.06)
	tw.tween_property(c, "scale", Vector2.ONE, 0.12)


func _shake_card(cv: Dictionary) -> void:
	var c: Control = cv["root"]
	var base := c.position
	var tw := create_tween()
	for i in 3:
		tw.tween_property(c, "position", base + Vector2(6 if i % 2 == 0 else -6, 0), 0.035)
	tw.tween_property(c, "position", base, 0.05)


func _show_toast(text: String, secs: float) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	toast_t = secs


func _push_report(key: String, args: Array) -> void:
	var text := _fmt(key, args)
	report_lines.push_front(text)
	if report_lines.size() > 2:
		report_lines.pop_back()
	_set_label(report_latest, report_lines[0] if report_lines.size() > 0 else "")
	_set_label(report_prev, report_lines[1] if report_lines.size() > 1 else "")


func _fmt(key: String, args: Array) -> String:
	var tpl := str(ui_text.get(key, key))
	if args.is_empty():
		return tpl
	return tpl % args


func _fmt_time(seconds: float) -> String:
	var s := int(ceil(maxf(0.0, seconds)))
	return "%02d:%02d" % [int(s / 60.0), s % 60]


# ---------------------------------------------------------------------------
# best time
# ---------------------------------------------------------------------------
func _best_path() -> String:
	return "user://%s.txt" % str(sim.stage.get("best_time_key", "best_time"))


func _load_best() -> void:
	if FileAccess.file_exists(_best_path()):
		var txt := FileAccess.get_file_as_string(_best_path()).strip_edges()
		best_time = float(txt) if txt.is_valid_float() else 0.0


func _save_best() -> void:
	var f := FileAccess.open(_best_path(), FileAccess.WRITE)
	if f != null:
		f.store_string("%.3f" % best_time)


func _update_title_best() -> void:
	if title_best == null:
		return
	if best_time > 0.0:
		title_best.text = _fmt("best_time", [_fmt_time(best_time)])
	else:
		title_best.text = ""


# ---------------------------------------------------------------------------
# world / units
# ---------------------------------------------------------------------------
func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	bg_root = Node2D.new()
	bg_root.name = "Background"
	world.add_child(bg_root)
	var bg_paths := ["res://assets/art/bg/bg_back.png", "res://assets/art/bg/bg_mid.png", "res://assets/art/bg/bg_fg.png"]
	for i in bg_paths.size():
		var s := Sprite2D.new()
		s.texture = _tex(bg_paths[i])
		s.centered = false
		s.position = Vector2.ZERO
		s.z_index = -10 + i
		bg_root.add_child(s)
		if i == 1:
			s.name = "MidLayer"
		elif i == 2:
			s.name = "FgLayer"
	ground_root = Node2D.new()
	ground_root.name = "Ground"
	world.add_child(ground_root)
	units_root = Node2D.new()
	units_root.name = "Units"
	world.add_child(units_root)
	fx_root = Node2D.new()
	fx_root.name = "Fx"
	world.add_child(fx_root)
	float_root = Node2D.new()
	float_root.name = "Floating"
	world.add_child(float_root)
	_build_embers()
	_build_vfx_pool()
	_build_float_pool()
	_build_projectile_pool()
	reticle = Sprite2D.new()
	reticle.texture = _tex("res://assets/art/ui/icons/target.png")
	reticle.centered = true
	reticle.scale = Vector2.ONE * 0.34
	reticle.modulate = Color(1.0, 0.78, 0.35, 0.75)
	reticle.z_index = 8
	reticle.visible = false
	ground_root.add_child(reticle)


func _build_embers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 22:
		var s := Sprite2D.new()
		s.texture = radial_tex
		s.position = Vector2(rng.randf_range(40, 1040), rng.randf_range(350, 2300))
		var sc := rng.randf_range(0.10, 0.32)
		s.scale = Vector2(sc, sc)
		s.modulate = Color(AMBER_HI if i % 3 else MINT, rng.randf_range(0.2, 0.55))
		s.z_index = -1
		bg_root.add_child(s)
		embers.append({"node": s, "bx": s.position.x, "by": s.position.y,
			"sp": rng.randf_range(9, 26), "ph": rng.randf_range(0, 6.28)})


func _update_embers() -> void:
	if bg_root == null:
		return
	var mid := bg_root.get_node_or_null("MidLayer") as Sprite2D
	if mid:
		mid.position = Vector2(sin(ambient * 0.18) * 4.0, sin(ambient * 0.13 + 1.0) * 3.0)
	var fg := bg_root.get_node_or_null("FgLayer") as Sprite2D
	if fg:
		fg.position = Vector2(sin(ambient * 0.26 + 2.0) * 6.0, 0)
	for e in embers:
		var n: Sprite2D = e["node"]
		var y: float = fmod(float(e["by"]) - ambient * float(e["sp"]) - 340.0, 1960.0) + 340.0
		n.position = Vector2(float(e["bx"]) + sin(ambient * 0.6 + float(e["ph"])) * 14.0, y)
		n.modulate.a = 0.2 + 0.3 * (0.5 + 0.5 * sin(ambient * 2.0 + float(e["ph"])))


func _build_ally_views() -> void:
	for u in sim.allies:
		_build_unit_view(u)


func _build_unit_view(u: Dictionary) -> void:
	if unit_views.has(u["id"]):
		return
	var is_boss: bool = bool(u["is_boss"])
	var frames_idle: Array = []
	var frames_attack: Array = []
	var display_h: float = float(u["display_h"])
	var pivot_y: float = 0.969
	if is_boss:
		pivot_y = 0.961
		var idle_sheet: Texture2D = _tex("res://assets/art/boss/boss_chilu_idle_2.png")
		var cast_sheet: Texture2D = _tex("res://assets/art/boss/boss_chilu_cast_2.png")
		for f in 2:
			var a := AtlasTexture.new()
			a.atlas = idle_sheet
			a.region = Rect2(f * 768, 0, 768, 768)
			frames_idle.append(a)
			var b := AtlasTexture.new()
			b.atlas = cast_sheet
			b.region = Rect2(f * 768, 0, 768, 768)
			frames_attack.append(b)
	else:
		var cfg: Dictionary = u["cfg"]
		pivot_y = float(cfg.get("pivot_y", 0.953))
		frames_idle = _atlas_frames(str(u["id"]) if u["faction"] == "ally" else str(cfg["id"]), "idle")
		frames_attack = _atlas_frames(str(u["id"]) if u["faction"] == "ally" else str(cfg["id"]),
			str(cfg.get("anim2", "attack")))
		if frames_idle.is_empty():
			frames_idle = frames_attack
		if frames_attack.is_empty():
			frames_attack = frames_idle
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture = frames_idle[0] if not frames_idle.is_empty() else null
	var cell := 768.0 if is_boss else 256.0
	sprite.offset = Vector2(-cell * 0.5, -cell * pivot_y)
	sprite.position = Vector2(float(u["x"]), float(u["y"]))
	sprite.scale = Vector2.ONE * (display_h / cell)
	sprite.z_index = 100 + int(float(u["y"]) / 10.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	units_root.add_child(sprite)
	var shadow := Sprite2D.new()
	shadow.texture = radial_tex
	shadow.position = Vector2(float(u["x"]), float(u["y"]) - 4.0)
	var sw := 300.0 if is_boss else 130.0
	shadow.scale = Vector2(sw / 24.0, sw / 96.0)
	shadow.modulate = Color(0, 0, 0, 0.55)
	shadow.z_index = sprite.z_index - 1
	units_root.add_child(shadow)
	var view := {
		"unit": u, "sprite": sprite, "shadow": shadow,
		"frames_idle": frames_idle, "frames_attack": frames_attack,
		"attack_t": 0.0, "attack_dur": 0.32, "dead_t": 0.0,
		"bar": null, "name": null, "banner": null, "fuse_label": null,
	}
	if u["faction"] == "ally":
		var bar := MiniBar.new()
		bar.size = Vector2(120, 12)
		bar.position = Vector2(float(u["x"]) - 60.0, float(u["y"]) - display_h - 18.0)
		bar.setup(_tex("res://assets/art/ui/ui_hp_ally_frame.png"),
			_tex("res://assets/art/ui/ui_hp_ally_fill.png"),
			_tex("res://assets/art/ui/ui_hp_shield_overlay.png"))
		bar.z_index = 600
		units_root.add_child(bar)
		view["bar"] = bar
		var nm := _label(str(u["display_name"]), Vector2(float(u["x"]) - 80.0, float(u["y"]) - display_h - 48.0),
			22, PAPER_HI, {"parent": units_root, "width": 160, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4, "z": 610})
		view["name"] = nm
		if bool(u["cfg"].get("captain", false)):
			var banner := Sprite2D.new()
			banner.texture = _tex("res://assets/art/ui/ui_captain_banner.png")
			banner.centered = true
			banner.scale = Vector2.ONE * (42.0 / 192.0)
			banner.position = Vector2(float(u["x"]), float(u["y"]) - display_h - 82.0)
			banner.z_index = 611
			units_root.add_child(banner)
			view["banner"] = banner
	elif u["faction"] == "enemy" and not is_boss:
		var bar2 := MiniBar.new()
		bar2.size = Vector2(96, 10)
		bar2.position = Vector2(float(u["x"]) - 48.0, float(u["y"]) - display_h - 14.0)
		bar2.setup(_tex("res://assets/art/ui/ui_hp_enemy_frame.png"),
			_tex("res://assets/art/ui/ui_hp_enemy_fill.png"))
		bar2.z_index = 600
		units_root.add_child(bar2)
		view["bar"] = bar2
		if str(u["cfg_id"]) == "charcoal_puppet":
			var fl := _label("!", Vector2(float(u["x"]) - 30.0, float(u["y"]) - display_h - 66.0),
				46, AMBER_HI, {"parent": units_root, "width": 60, "align": HORIZONTAL_ALIGNMENT_CENTER,
				"outline": 6, "z": 620})
			fl.visible = false
			view["fuse_label"] = fl
	unit_views[u["id"]] = view


func _atlas_frames(key: String, anim: String) -> Array:
	var out: Array = []
	for f in 4:
		var rk := "%s_%s_%d" % [key, anim, f]
		if battle_regions.has(rk):
			var r: Array = battle_regions[rk]
			var at := AtlasTexture.new()
			at.atlas = atlas_tex
			at.region = Rect2(r[0], r[1], r[2], r[3])
			out.append(at)
	if out.is_empty():
		var path := "res://assets/art/chars/%s_%s_4.png" % [key, anim] if key in ALLY_KEYS else "res://assets/art/enemies/%s_%s_4.png" % [key, anim]
		var sheet: Texture2D = load(path)
		if sheet != null:
			for f in 4:
				var at2 := AtlasTexture.new()
				at2.atlas = sheet
				at2.region = Rect2(f * sheet.get_height(), 0, sheet.get_height(), sheet.get_height())
				out.append(at2)
	return out


func _clear_battle_view() -> void:
	for id in unit_views.keys():
		var v: Dictionary = unit_views[id]
		(v["sprite"] as Node).queue_free()
		(v["shadow"] as Node).queue_free()
		if v["bar"] != null:
			(v["bar"] as Node).queue_free()
		if v["name"] != null:
			(v["name"] as Node).queue_free()
		if v["banner"] != null:
			(v["banner"] as Node).queue_free()
		if v["fuse_label"] != null:
			(v["fuse_label"] as Node).queue_free()
	unit_views.clear()
	for v in vfx_active:
		(v["node"] as Node).visible = false
		v["active"] = false
	vfx_active.clear()
	for p in float_pool:
		(p["label"] as Label).visible = false
		p["t"] = 99.0
	for p in projectile_pool:
		(p as Node2D).visible = false
	report_lines.clear()
	_set_label(report_latest, "")
	_set_label(report_prev, "")
	reticle.visible = false
	boss_group.visible = false
	toast_t = 0.0
	toast_label.visible = false
	shake_t = 0.0
	world.position = Vector2.ZERO


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 5
	add_child(ui_layer)
	hud = Control.new()
	hud.name = "HUD"
	hud.size = Vector2(W, H)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hud)

	_texrect("res://assets/art/ui/ui_bottom_rail.png", Vector2(0, 1830), Vector2(W, 570), hud, -2)
	_build_top_hud()
	_build_report_and_controls()
	_build_cards()
	toast_label = _label("", Vector2(240, 392), 30, AMBER_HI,
		{"parent": hud, "width": 600, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 6, "z": 30})
	toast_label.visible = false
	fps_label = _label("", Vector2(880, 20), 22, DIM,
		{"parent": hud, "width": 180, "align": HORIZONTAL_ALIGNMENT_RIGHT, "outline": 3, "z": 30})
	fps_label.visible = false


func _build_top_hud() -> void:
	_texrect("res://assets/art/chars/avatar_shen_256.png", Vector2(48, 96), Vector2(96, 96), hud, 4)
	_texrect("res://assets/art/boss/boss_chilu_avatar_256.png", Vector2(936, 96), Vector2(96, 96), hud, 4)
	_texrect("res://assets/art/ui/ui_chip_realm.png", Vector2(160, 96), Vector2(190, 56), hud, 3)
	_label(ui_text.get("realm_ally", "炼气七层"), Vector2(168, 110), 28, PAPER_HI,
		{"parent": hud, "width": 174, "align": HORIZONTAL_ALIGNMENT_CENTER, "z": 4})
	_label(ui_text.get("power", "战力"), Vector2(160, 160), 24, DIM, {"parent": hud, "z": 4})
	_label(_thousands(int(sim.stage.get("power_ally_display", 12480))), Vector2(214, 154), 34, AMBER_HI,
		{"parent": hud, "z": 4})
	_texrect("res://assets/art/ui/ui_chip_enemy.png", Vector2(700, 96), Vector2(236, 56), hud, 3)
	_label(ui_text.get("realm_enemy", "蚀灵 · 炼气六层"), Vector2(706, 110), 24, Color("d8cfe0"),
		{"parent": hud, "width": 224, "align": HORIZONTAL_ALIGNMENT_CENTER, "z": 4})
	_label(ui_text.get("power", "战力"), Vector2(700, 160), 24, DIM, {"parent": hud, "z": 4})
	_label(_thousands(int(sim.stage.get("power_enemy_display", 9760))), Vector2(754, 154), 34, Color("e6c4ac"),
		{"parent": hud, "z": 4})

	_texrect("res://assets/art/ui/ui_plaque_stage.png", Vector2(380, 80), Vector2(320, 142), hud, 3)
	_label(ui_text.get("stage", "1-7"), Vector2(380, 92), 64, AMBER_HI,
		{"parent": hud, "font": FONT_SERIF, "width": 320, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 6, "z": 4})
	_label(ui_text.get("stage_name", "长明炉道"), Vector2(380, 176), 26, PAPER,
		{"parent": hud, "width": 320, "align": HORIZONTAL_ALIGNMENT_CENTER, "z": 4})

	timer_bar = MiniBar.new()
	timer_bar.position = Vector2(390, 238)
	timer_bar.size = Vector2(300, 22)
	timer_bar.z_index = 5
	hud.add_child(timer_bar)
	timer_bar.setup(_tex("res://assets/art/ui/ui_timer_frame.png"), _tex("res://assets/art/ui/ui_timer_fill.png"))
	timer_label = _label("01:30", Vector2(390, 252), 32, PAPER_HI,
		{"parent": hud, "width": 300, "align": HORIZONTAL_ALIGNMENT_CENTER, "z": 5})

	boss_group = Control.new()
	boss_group.size = Vector2(W, 400)
	boss_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_group.z_index = 6
	hud.add_child(boss_group)
	boss_name_label = _label(ui_text.get("boss_name", "噬脉傀·赤炉"), Vector2(280, 302), 26, Color("e8c9b4"),
		{"parent": boss_group, "width": 520, "align": HORIZONTAL_ALIGNMENT_CENTER, "z": 6})
	boss_bar = MiniBar.new()
	boss_bar.position = Vector2(280, 336)
	boss_bar.size = Vector2(520, 18)
	boss_bar.z_index = 6
	boss_group.add_child(boss_bar)
	boss_bar.setup(_tex("res://assets/art/ui/ui_hp_boss_frame.png"), _tex("res://assets/art/ui/ui_hp_boss_fill.png"))
	boss_group.visible = false

	_texrect("res://assets/art/ui/ui_report_strip.png", Vector2(48, 1840), Vector2(984, 100), hud, 6)
	_texrect("res://assets/art/ui/ui_seal_captain.png", Vector2(64, 1856), Vector2(48, 48), hud, 7)


func _build_report_and_controls() -> void:
	report_latest = _label("", Vector2(132, 1854), 30, PAPER_HI, {"parent": hud, "z": 7, "outline": 4})
	report_prev = _label("", Vector2(132, 1902), 21, DIM, {"parent": hud, "z": 7, "outline": 3})
	wave_label = _label("", Vector2(700, 1874), 22, DIM,
		{"parent": hud, "width": 300, "align": HORIZONTAL_ALIGNMENT_RIGHT, "z": 7})
	hint_label = _label(ui_text.get("hint_manual", ""), Vector2(190, 1974), 22, Color(1, 0.79, 0.44, 0.8),
		{"parent": hud, "width": 420, "z": 7})

	button_views["trust"] = _make_button(hud,
		"res://assets/art/ui/ui_button_trust_off.png", "res://assets/art/ui/ui_button_trust_on.png",
		Vector2(48, 1950), Vector2(120, 88), ui_text.get("trust", "托管"),
		"res://assets/art/ui/icons/trust.png", 22, _on_trust_pressed)
	button_views["auto"] = _make_button(hud,
		"res://assets/art/ui/ui_button_auto_off.png", "res://assets/art/ui/ui_button_auto_on.png",
		Vector2(700, 1950), Vector2(120, 88), ui_text.get("auto", "自动"),
		"res://assets/art/ui/icons/auto.png", 22, _on_auto_pressed)
	button_views["speed"] = _make_button(hud,
		"res://assets/art/ui/ui_button_speed_1.png", "res://assets/art/ui/ui_button_speed_2.png",
		Vector2(832, 1950), Vector2(112, 88), ui_text.get("speed_1", "×1"),
		"res://assets/art/ui/icons/speed.png", 22, _on_speed_pressed)
	button_views["back"] = _make_button(hud,
		"res://assets/art/ui/ui_button_back.png", "res://assets/art/ui/ui_button_back.png",
		Vector2(944, 1950), Vector2(88, 88), ui_text.get("back", "返回"),
		"res://assets/art/ui/icons/back.png", 20, _on_back_pressed)


func _build_cards() -> void:
	var xs := [62.0, 390.0, 718.0]
	for i in ALLY_KEYS.size():
		var key: String = ALLY_KEYS[i]
		var cv := _make_card(key, xs[i], 2050.0)
		card_views[key] = cv


func _make_card(key: String, x: float, y: float) -> Dictionary:
	var u: Dictionary = sim.get_ally(key)
	var cfg: Dictionary = u["cfg"]
	var root := Control.new()
	root.position = Vector2(x, y)
	root.size = Vector2(300, 260)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	_texrect(str(cfg["card"]), Vector2.ZERO, Vector2(300, 260), root, 0)
	_texrect("res://assets/art/ui/ui_portrait_frame.png", Vector2(10, 48), Vector2(118, 118), root, 2)
	_texrect(str(cfg["portrait"]), Vector2(18, 56), Vector2(102, 102), root, 3)
	var nm := _label(str(cfg["display_name"]), Vector2(136, 50), 30, PAPER_HI, {"parent": root, "z": 8})
	_label(str(cfg["role"]), Vector2(136, 90), 20, Color(0.78, 0.75, 0.68, 1.0), {"parent": root, "z": 8})
	_label("Lv %d" % int(cfg.get("level", 1)), Vector2(136, 116), 24, AMBER_HI, {"parent": root, "z": 8})
	for s in 5:
		var sp := "res://assets/art/ui/ui_star_on.png" if s < int(cfg.get("star", 1)) else "res://assets/art/ui/ui_star_off.png"
		_texrect(sp, Vector2(136 + s * 21, 148), Vector2(20, 20), root, 8)
	var hp := MiniBar.new()
	hp.position = Vector2(124, 172)
	hp.size = Vector2(160, 14)
	hp.z_index = 9
	root.add_child(hp)
	hp.setup(_tex("res://assets/art/ui/ui_hp_ally_frame.png"), _tex("res://assets/art/ui/ui_hp_ally_fill.png"))
	var skill_icon := _texrect(str(cfg["skill_icon"]), Vector2(18, 188), Vector2(50, 50), root, 8)
	var cd_ring := CdRing.new()
	cd_ring.position = Vector2(14, 184)
	cd_ring.size = Vector2(58, 58)
	cd_ring.z_index = 10
	root.add_child(cd_ring)
	var overlay := ColorRect.new()
	overlay.position = Vector2(8, 44)
	overlay.size = Vector2(284, 208)
	overlay.color = Color(0.04, 0.05, 0.06, 0.0)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 6
	root.add_child(overlay)
	var skill_name := _label(str(sim.skill_cfg[str(cfg["skill_id"])]["display_name"]), Vector2(80, 188), 20, PAPER,
		{"parent": root, "z": 8})
	var cd_text := _label(ui_text.get("ready", "就绪"), Vector2(80, 214), 18, MINT, {"parent": root, "z": 8})
	var seal: TextureRect = _texrect("res://assets/art/ui/ui_seal_captain.png", Vector2(12, 14), Vector2(50, 50), root, 12)
	seal.visible = bool(cfg.get("captain", false))
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.position = Vector2.ZERO
	btn.size = Vector2(300, 260)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	btn.z_index = 20
	root.add_child(btn)
	btn.pressed.connect(func(): _on_card_pressed(key))
	return {
		"root": root, "name": nm, "hp": hp, "skill_icon": skill_icon, "cd_ring": cd_ring,
		"overlay": overlay, "cd_text": cd_text, "skill_name": skill_name, "seal": seal, "button": btn,
	}


func _make_button(parent: Control, normal_path: String, on_path: String, pos: Vector2, size: Vector2,
		text: String, icon_path: String, font_size: int, cb: Callable) -> Dictionary:
	var b := TextureButton.new()
	b.texture_normal = _tex(normal_path)
	b.texture_pressed = _tex(on_path)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.position = pos
	b.size = size
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.z_index = 8
	parent.add_child(b)
	b.pressed.connect(cb)
	var icon := _texrect(icon_path, pos + Vector2(size.x * 0.5 - 17, 12), Vector2(34, 34), parent, 9)
	var lbl := _label(text, pos + Vector2(4, maxf(48.0, size.y * 0.44)), font_size, PAPER_HI,
		{"parent": parent, "width": size.x - 8, "height": font_size + 10,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4, "z": 9})
	return {"btn": b, "normal": normal_path, "on": on_path, "icon": icon, "label": lbl}


func _set_button_state(key: String, on: bool, text: String) -> void:
	var bv: Dictionary = button_views[key]
	var btn: TextureButton = bv["btn"]
	var path: String = bv["on"] if on else bv["normal"]
	if btn.texture_normal != _tex(path):
		btn.texture_normal = _tex(path)
		btn.texture_pressed = _tex(path)
	_set_label(bv["label"] as Label, text)


# ---------------------------------------------------------------------------
# title / result overlays
# ---------------------------------------------------------------------------
func _build_title() -> void:
	title_layer = Control.new()
	title_layer.name = "Title"
	title_layer.size = Vector2(W, H)
	title_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	title_layer.z_index = 1000
	ui_layer.add_child(title_layer)
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = Vector2(W, H)
	dim.color = Color(0.025, 0.03, 0.035, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	title_layer.add_child(dim)
	_texrect("res://assets/art/ui/ui_logo_1024x512.png", Vector2(140, 470), Vector2(800, 400), title_layer, 2)
	var note := _label(ui_text.get("demo_note", "试玩版 · 原创演示"), Vector2(290, 920), 30, AMBER_HI,
		{"parent": title_layer, "width": 500, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4, "z": 3})
	note.modulate.a = 0.95
	var enter_pos := Vector2(300, 1080)
	var enter := TextureButton.new()
	enter.texture_normal = _tex("res://assets/art/ui/ui_button_title.png")
	enter.texture_pressed = _tex("res://assets/art/ui/ui_button_title.png")
	enter.ignore_texture_size = true
	enter.stretch_mode = TextureButton.STRETCH_SCALE
	enter.position = enter_pos
	enter.size = Vector2(480, 150)
	enter.focus_mode = Control.FOCUS_NONE
	enter.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	enter.z_index = 4
	title_layer.add_child(enter)
	enter.pressed.connect(_on_title_enter)
	_label("%s · %s" % [ui_text.get("enter", "下地宫"), ui_text.get("stage", "1-7")],
		enter_pos + Vector2(0, 44), 48, PAPER_HI,
		{"parent": title_layer, "width": 480, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 6, "z": 5,
		"font": FONT_SERIF})
	_label("3 人小队 · 托管 / 自动 / 点卡", Vector2(290, 1300), 26, PAPER,
		{"parent": title_layer, "width": 500, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4, "z": 3})
	title_best = _label("", Vector2(290, 1370), 30, AMBER_HI,
		{"parent": title_layer, "width": 500, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4, "z": 3})
	_label("手动点卡 · 把流火符留给赤炉", Vector2(290, 1460), 26, Color(0.85, 0.8, 0.7, 0.85),
		{"parent": title_layer, "width": 500, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 3, "z": 3})
	_label("原创美术 / 文案 · 未使用参考游戏素材", Vector2(140, 2200), 22, Color(0.65, 0.62, 0.55, 0.8),
		{"parent": title_layer, "width": 800, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 3, "z": 3})


func _build_result() -> void:
	result_layer = Control.new()
	result_layer.name = "Result"
	result_layer.size = Vector2(W, H)
	result_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	result_layer.z_index = 1001
	ui_layer.add_child(result_layer)
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = Vector2(W, H)
	dim.color = Color(0.02, 0.025, 0.03, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	result_layer.add_child(dim)
	var panel := NinePatchRect.new()
	panel.texture = _tex("res://assets/art/ui/ui_panel_ink.png")
	panel.patch_margin_left = 56
	panel.patch_margin_top = 56
	panel.patch_margin_right = 56
	panel.patch_margin_bottom = 56
	panel.position = Vector2(90, 620)
	panel.size = Vector2(900, 960)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_layer.add_child(panel)
	result_icon = _texrect("res://assets/art/ui/icons/victory.png", Vector2(492, 690), Vector2(96, 96), result_layer, 3)
	result_title = _label("", Vector2(190, 816), 78, PAPER_HI,
		{"parent": result_layer, "width": 700, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 6,
		"z": 4, "font": FONT_SERIF})
	result_big = _label("", Vector2(190, 930), 60, AMBER_HI,
		{"parent": result_layer, "width": 700, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 5, "z": 4})
	result_sub = _label("", Vector2(210, 1024), 30, PAPER,
		{"parent": result_layer, "width": 660, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4, "z": 4})
	result_surv = _label("", Vector2(210, 1072), 28, DIM,
		{"parent": result_layer, "width": 660, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 3, "z": 4})
	trust_countdown_label = _label("", Vector2(210, 1130), 28, AMBER_HI,
		{"parent": result_layer, "width": 660, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4, "z": 4})
	trust_cancel_label = _label(ui_text.get("trust_cancel", ""), Vector2(210, 1168), 22, DIM,
		{"parent": result_layer, "width": 660, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 3, "z": 4})
	var retry := _make_button(result_layer, "res://assets/art/ui/ui_button_auto_on.png",
		"res://assets/art/ui/ui_button_auto_on.png", Vector2(140, 1230), Vector2(320, 110),
		ui_text.get("retry", "再战"), "res://assets/art/ui/icons/sword.png", 34, _on_retry_pressed)
	# _make_button adds children to result_layer; move label color to ink for the amber button
	(retry["label"] as Label).add_theme_color_override("font_color", Color("221409"))
	var home := _make_button(result_layer, "res://assets/art/ui/ui_button_trust_off.png",
		"res://assets/art/ui/ui_button_trust_on.png", Vector2(620, 1230), Vector2(320, 110),
		ui_text.get("home", "返回山门"), "res://assets/art/ui/icons/back.png", 34, _on_home_pressed)
	home["btn"].texture_pressed = _tex("res://assets/art/ui/ui_button_trust_off.png")
	next_locked_btn = TextureButton.new()
	next_locked_btn.texture_normal = _tex("res://assets/art/ui/ui_button_trust_off.png")
	next_locked_btn.ignore_texture_size = true
	next_locked_btn.stretch_mode = TextureButton.STRETCH_SCALE
	next_locked_btn.position = Vector2(360, 1430)
	next_locked_btn.size = Vector2(360, 84)
	next_locked_btn.disabled = true
	next_locked_btn.modulate = Color(1, 1, 1, 0.38)
	next_locked_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_locked_btn.z_index = 4
	result_layer.add_child(next_locked_btn)
	_label(str(ui_text.get("next_stage", "下一关")), Vector2(360, 1440), 28, DIM,
		{"parent": result_layer, "width": 360, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 3, "z": 5})
	_label(str(ui_text.get("next_locked", "试玩版止步 1-7")), Vector2(360, 1478), 20, DIM,
		{"parent": result_layer, "width": 360, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 3, "z": 5})
	result_layer.visible = false


# ---------------------------------------------------------------------------
# pools / vfx
# ---------------------------------------------------------------------------
func _build_vfx_pool() -> void:
	for name in VFX_DEFS.keys():
		var sheet := _tex("res://assets/art/vfx/%s_8.png" % name)
		var frames: Array = []
		for f in 8:
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2(f * 256, 0, 256, 256)
			frames.append(at)
		var pool: Array = []
		var count := 10 if name == "warn_circle" else 6
		for i in count:
			var s := Sprite2D.new()
			s.centered = true
			s.visible = false
			s.z_index = 400
			s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			s.material = VFX_ADD if bool(VFX_DEFS[name]["add"]) else VFX_MIX
			fx_root.add_child(s)
			var item := {"node": s, "frames": frames, "fps": float(VFX_DEFS[name]["fps"]),
				"active": false, "t": 0.0, "ttl": 0.0, "loop": false, "alpha": 1.0, "name": name}
			pool.append(item)
			vfx_active.append(item)
		vfx_pool[name] = pool


func _play_vfx(name: String, pos: Vector2, scale: float, alpha: float = 0.85,
		loop: bool = false, ttl: float = 0.0, z: int = 400, tint: Color = Color.WHITE) -> Dictionary:
	var pool: Array = vfx_pool.get(name, [])
	if pool.is_empty():
		return {}
	var chosen: Dictionary = {}
	for item in pool:
		if not item["active"]:
			chosen = item
			break
	if chosen.is_empty():
		var oldest_t := -1.0
		for item in pool:
			if float(item["t"]) > oldest_t:
				oldest_t = float(item["t"])
				chosen = item
	chosen["active"] = true
	chosen["t"] = 0.0
	chosen["ttl"] = ttl
	chosen["loop"] = loop
	chosen["alpha"] = alpha
	var node: Sprite2D = chosen["node"]
	node.visible = true
	node.texture = chosen["frames"][0]
	node.position = pos
	node.scale = Vector2.ONE * scale
	node.z_index = z
	node.modulate = Color(tint.r, tint.g, tint.b, alpha)
	return chosen


func _build_float_pool() -> void:
	for i in 8:
		var l := Label.new()
		l.visible = false
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.03, 0.95))
		l.size = Vector2(220, 70)
		l.z_index = 800
		float_root.add_child(l)
		float_pool.append({"label": l, "t": 99.0, "start": Vector2.ZERO, "dur": 0.55, "rise": 48.0})


func _spawn_float(text: String, pos: Vector2, fs: int, color: Color) -> void:
	var chosen: Dictionary = {}
	for item in float_pool:
		if not (item["label"] as Label).visible:
			chosen = item
			break
	if chosen.is_empty():
		var oldest := -1.0
		for item in float_pool:
			if float(item["t"]) > oldest:
				oldest = float(item["t"])
				chosen = item
	var l: Label = chosen["label"]
	l.text = text
	l.visible = true
	l.add_theme_font_override("font", FONT_BOLD)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.size = Vector2(220, fs + 24)
	l.position = pos - Vector2(110, fs)
	l.modulate.a = 1.0
	chosen["t"] = 0.0
	chosen["start"] = l.position


func _build_projectile_pool() -> void:
	for i in 12:
		var s := Sprite2D.new()
		s.texture = radial_tex
		s.centered = true
		s.scale = Vector2(0.42, 0.42)
		s.modulate = Color(1.0, 0.55, 0.22, 0.95)
		s.visible = false
		s.z_index = 300
		fx_root.add_child(s)
		projectile_pool.append(s)


# ---------------------------------------------------------------------------
# events
# ---------------------------------------------------------------------------
func _process_events() -> void:
	if sim == null:
		return
	for ev in sim.take_events():
		var t := str(ev.get("type", ""))
		match t:
			"battle_start":
				pass
			"wave_warning":
				_show_wave_warning(ev)
			"spawn":
				var u: Dictionary = sim.get_enemy(str(ev["unit"]))
				if not u.is_empty():
					_build_unit_view(u)
			"boss_spawn":
				var b: Dictionary = sim.get_enemy(str(ev["unit"]))
				if not b.is_empty():
					_build_unit_view(b)
				boss_group.visible = true
				_shake(3.0)
			"attack":
				_on_attack_event(ev)
			"cast_start":
				_on_cast_start(ev)
			"skill_impact":
				var vfx_name := str(ev.get("vfx", "hit_spark"))
				var vfx_scale: float = float({"talisman_fire": 1.3, "heal_petals": 1.2, "shield_hex": 1.1}.get(vfx_name, 1.0))
				_play_vfx(vfx_name, ev["pos"], float(vfx_scale), 0.7, false, 0.0, 420)
			"damage":
				_on_damage_event(ev)
			"heal":
				_spawn_float("+%d" % int(ev["amount"]), ev["pos"], 40, MINT)
			"shield":
				_spawn_float("盾 %d" % int(ev["amount"]), ev["pos"], 34, AMBER_HI)
			"hit":
				_play_vfx("hit_spark", ev["pos"], 0.5, 0.65, false, 0.0, 420)
			"telegraph":
				_play_vfx("warn_circle", ev["pos"], float(ev["radius"]) / 128.0, 0.45, true,
					float(ev["duration"]), 6, Color(1.0, 0.78, 0.38))
			"telegraph_end":
				pass
			"ground_burn":
				_play_vfx("warn_circle", ev["pos"], float(ev["radius"]) / 128.0, 0.28, true,
					float(ev["duration"]), 4, Color(1.0, 0.45, 0.2))
			"ground_burn_end":
				pass
			"fuse_start":
				_show_fuse(ev)
			"fuse_explode":
				_play_vfx("death_ember", ev["pos"], 1.4, 0.8, false, 0.0, 410)
				_play_vfx("warn_circle", ev["pos"], float(ev["radius"]) / 128.0, 0.45, false, 0.4, 405)
				_shake(3.0)
			"windup":
				_play_vfx("fuse_pulse", ev["pos"] + Vector2(0, -40), 0.7, 0.55, false, 0.0, 405)
			"shoot":
				pass
			"boss_cast":
				_on_boss_cast(ev)
			"unit_died":
				_on_unit_died(ev)
			"shake":
				_shake(float(ev.get("strength", 2.0)))
			"result":
				_open_result()
			"report":
				_push_report(str(ev.get("key", "")), ev.get("args", []))
			"wave_clear":
				pass
			"wipe_pending":
				_show_toast(ui_text.get("defeat_wipe", ""), 1.2)


func _show_wave_warning(ev: Dictionary) -> void:
	var marks: Array = ev.get("marks", [])
	var dur := float(ev.get("duration", 1.0))
	var sc := 1.9 if bool(ev.get("boss", false)) else 1.5
	for m in marks:
		_play_vfx("warn_circle", m, sc, 0.3, true, dur, 6, Color(1.0, 0.8, 0.42))


func _show_fuse(ev: Dictionary) -> void:
	var pos: Vector2 = ev["pos"]
	_play_vfx("fuse_pulse", pos + Vector2(0, -40), 0.9, 0.75, true, float(ev["duration"]), 405, Color(1.0, 0.5, 0.25))
	var u: Dictionary = sim.get_enemy(str(ev["unit"]))
	if not u.is_empty():
		var v: Dictionary = unit_views.get(u["id"], {})
		if not v.is_empty() and v["fuse_label"] != null:
			(v["fuse_label"] as Label).visible = true


func _on_attack_event(ev: Dictionary) -> void:
	var src_id := str(ev.get("unit", ""))
	var tgt_id := str(ev.get("target", ""))
	var src: Dictionary = sim.get_ally(src_id)
	if src.is_empty():
		src = sim.get_enemy(src_id)
	var tgt: Dictionary = sim.get_enemy(tgt_id)
	if tgt.is_empty():
		tgt = sim.get_ally(tgt_id)
	if src.is_empty() or tgt.is_empty():
		return
	var v: Dictionary = unit_views.get(src_id, {})
	if not v.is_empty():
		v["attack_t"] = float(v.get("attack_dur", 0.32))
	var pos := Vector2(float(tgt["x"]), float(tgt["y"]) - float(tgt["display_h"]) * 0.45)
	if src["faction"] == "ally":
		var key := str(src["cfg_id"])
		if key == "shen":
			_play_vfx("sword_arc", pos, 0.8, 0.55, false, 0.0, 420)
		elif key == "cen":
			_play_vfx("hit_spark", pos, 0.5, 0.6, false, 0.0, 420, Color(1.0, 0.65, 0.35))
		else:
			_play_vfx("hit_spark", pos, 0.45, 0.55, false, 0.0, 420, Color(0.6, 1.0, 0.82))
	else:
		_play_vfx("hit_spark", pos, 0.5, 0.55, false, 0.0, 420, Color(1.0, 0.55, 0.35))


func _on_cast_start(ev: Dictionary) -> void:
	var v: Dictionary = unit_views.get(str(ev.get("unit", "")), {})
	if not v.is_empty():
		v["attack_t"] = 0.36


func _on_damage_event(ev: Dictionary) -> void:
	var kind := str(ev.get("kind", "normal"))
	var faction := str(ev.get("faction", "enemy"))
	var amount := int(ev.get("amount", 0))
	var pos: Vector2 = ev["pos"]
	if kind == "burn":
		_spawn_float(str(amount), pos, 34, Color("ff8a4a"))
	elif kind == "skill":
		_spawn_float(str(amount), pos, 54, AMBER if faction == "enemy" else RED)
	elif faction == "ally":
		_spawn_float(str(amount), pos, 40, RED)
	else:
		_spawn_float(str(amount), pos, 46, PAPER_HI)


func _on_boss_cast(ev: Dictionary) -> void:
	var v: Dictionary = unit_views.get(str(ev.get("unit", "")), {})
	if not v.is_empty():
		v["attack_t"] = 0.9


func _on_unit_died(ev: Dictionary) -> void:
	var v: Dictionary = unit_views.get(str(ev.get("unit", "")), {})
	if v.is_empty():
		return
	var pos: Vector2 = ev["pos"]
	if bool(ev.get("boss", false)):
		_play_vfx("death_ember", pos, 2.6, 0.9, false, 0.0, 410)
		_shake(3.0)
	elif str(ev.get("faction", "")) == "enemy":
		_play_vfx("death_ember", pos, 1.3, 0.8, false, 0.0, 410)
	if v["fuse_label"] != null:
		(v["fuse_label"] as Label).visible = false
	if v["bar"] != null:
		(v["bar"] as Control).visible = false
	if v["name"] != null:
		(v["name"] as Label).visible = false
	if v["banner"] != null:
		(v["banner"] as Node2D).visible = false


# ---------------------------------------------------------------------------
# view tick
# ---------------------------------------------------------------------------
func _tick_view(dt: float) -> void:
	for id in unit_views.keys():
		var v: Dictionary = unit_views[id]
		var u: Dictionary = v["unit"]
		var sprite: Sprite2D = v["sprite"]
		if not u["alive"]:
			v["dead_t"] = float(v["dead_t"]) + dt
			if u["faction"] == "ally":
				var a := clampf(1.0 - float(v["dead_t"]) / 1.6, 0.0, 1.0)
				sprite.modulate = Color(0.38, 0.38, 0.42, a)
				if float(v["dead_t"]) > 1.6:
					sprite.visible = false
					(v["shadow"] as Node2D).visible = false
			else:
				if float(v["dead_t"]) > 0.25:
					sprite.visible = false
					(v["shadow"] as Node2D).visible = false
			continue
		var bob := 0.0 if bool(u["is_boss"]) else sin(ambient * 2.1 + float(u["y"]) * 0.01) * 2.0
		sprite.position = Vector2(float(u["x"]), float(u["y"]) + bob)
		sprite.z_index = 100 + int(float(u["y"]) / 10.0)
		(v["shadow"] as Sprite2D).position = Vector2(float(u["x"]), float(u["y"]) - 4.0)
		(v["shadow"] as Sprite2D).z_index = sprite.z_index - 1
		var attack_t := float(v["attack_t"])
		if attack_t > 0.0:
			v["attack_t"] = maxf(0.0, attack_t - dt)
			var dur := float(v.get("attack_dur", 0.32))
			var prog := 1.0 - attack_t / dur
			var idx := int(clampf(prog, 0.0, 0.999) * float(v["frames_attack"].size()))
			if not v["frames_attack"].is_empty():
				sprite.texture = v["frames_attack"][idx]
		else:
			var fidx := int(ambient * 6.0 + float(u["y"]) * 0.01) % maxi(1, v["frames_idle"].size())
			if not v["frames_idle"].is_empty():
				sprite.texture = v["frames_idle"][fidx]
		if bool(u["is_boss"]):
			var k := 1.0 + sin(ambient * 1.2) * 0.006
			var base_scale := float(u["display_h"]) / 768.0
			sprite.scale = Vector2(base_scale * k, base_scale * k)
		if v["bar"] != null and (v["bar"] as Control).visible:
			var bar: Control = v["bar"]
			var bar_w := bar.size.x
			bar.position = Vector2(float(u["x"]) - bar_w * 0.5, float(u["y"]) - float(u["display_h"]) - 18.0)
			(bar as MiniBar).set_ratio(float(u["hp"]) / float(u["max_hp"]), float(u["shield"]) > 0.0)
		if v["name"] != null:
			(v["name"] as Label).position = Vector2(float(u["x"]) - 80.0, float(u["y"]) - float(u["display_h"]) - 48.0)
		if v["banner"] != null:
			(v["banner"] as Sprite2D).position = Vector2(float(u["x"]), float(u["y"]) - float(u["display_h"]) - 82.0)
		if v["fuse_label"] != null:
			var fl: Label = v["fuse_label"]
			fl.visible = bool(u["fuse_active"])
			fl.position = Vector2(float(u["x"]) - 30.0, float(u["y"]) - float(u["display_h"]) - 66.0)
			fl.modulate.a = 0.65 + 0.35 * sin(ambient * 14.0)
	_update_vfx(dt)
	_update_floats(dt)
	_update_projectiles()
	_update_reticle()
	_update_shake(dt)
	if toast_t > 0.0:
		toast_t -= dt
		toast_label.visible = true
		toast_label.modulate.a = clampf(toast_t / 0.4, 0.0, 1.0)
		if toast_t <= 0.0:
			toast_label.visible = false


func _update_vfx(dt: float) -> void:
	for item in vfx_active:
		if not item["active"]:
			continue
		item["t"] = float(item["t"]) + dt
		var t := float(item["t"])
		var frames: Array = item["frames"]
		var node: Sprite2D = item["node"]
		if bool(item["loop"]):
			var idx := int(t * float(item["fps"])) % frames.size()
			node.texture = frames[idx]
			if float(item["ttl"]) > 0.0 and t >= float(item["ttl"]):
				item["active"] = false
				node.visible = false
			else:
				node.modulate.a = float(item["alpha"]) * (0.72 + 0.28 * sin(ambient * 8.0))
		else:
			var idx2 := int(t * float(item["fps"]))
			if idx2 >= frames.size():
				item["active"] = false
				node.visible = false
			else:
				node.texture = frames[idx2]


func _update_floats(dt: float) -> void:
	for item in float_pool:
		var l: Label = item["label"]
		if not l.visible:
			continue
		item["t"] = float(item["t"]) + dt
		var t := float(item["t"])
		var dur := float(item["dur"])
		if t >= dur:
			l.visible = false
			continue
		var k := t / dur
		l.position = Vector2((item["start"] as Vector2).x, (item["start"] as Vector2).y - float(item["rise"]) * (1.0 - pow(1.0 - k, 2.0)))
		l.modulate.a = 1.0 - k * k


func _update_projectiles() -> void:
	var n := 0
	if sim != null:
		for p in sim.projectiles:
			if n >= projectile_pool.size():
				break
			var s: Sprite2D = projectile_pool[n]
			s.position = Vector2(float(p["x"]), float(p["y"]))
			s.visible = true
			n += 1
	for i in range(n, projectile_pool.size()):
		(projectile_pool[i] as Sprite2D).visible = false


func _update_reticle() -> void:
	if sim == null or screen != "battle" or result_open:
		reticle.visible = false
		return
	var focus: Dictionary = {}
	if not sim.allies.is_empty():
		var shen: Dictionary = sim.allies[0]
		focus = sim.get_enemy(str(shen.get("target_id", "")))
	if focus.is_empty() or not focus["alive"]:
		focus = _nearest_enemy_to(Vector2(540, 1500))
	if focus.is_empty():
		reticle.visible = false
		return
	reticle.visible = true
	reticle.position = Vector2(float(focus["x"]), float(focus["y"]) + 6.0)
	var s := 0.32 + 0.04 * sin(ambient * 5.0)
	reticle.scale = Vector2(s, s)


func _nearest_enemy_to(pos: Vector2) -> Dictionary:
	var best := {}
	var bd := 1e20
	for e in sim.enemies:
		if not e["alive"]:
			continue
		var d := pos.distance_to(Vector2(float(e["x"]), float(e["y"])))
		if d < bd:
			bd = d
			best = e
	return best


func _shake(strength: float) -> void:
	shake_strength = minf(3.0, strength)
	shake_t = 0.16


func _update_shake(dt: float) -> void:
	if shake_t <= 0.0:
		world.position = Vector2.ZERO
		return
	shake_t = maxf(0.0, shake_t - dt)
	var amp := shake_strength * (shake_t / 0.16)
	world.position = Vector2(sin(ambient * 160.0) * amp, cos(ambient * 190.0) * amp * 0.7)


# ---------------------------------------------------------------------------
# UI refresh
# ---------------------------------------------------------------------------
func _refresh_ui() -> void:
	if sim == null or timer_label == null:
		return
	var left: float = sim.time_left()
	_set_label(timer_label, _fmt_time(left))
	timer_label.add_theme_color_override("font_color", RED if left <= 15.0 else PAPER_HI)
	if timer_bar != null:
		timer_bar.set_ratio(left / maxf(1.0, sim.time_limit))
		var want_fill := _tex("res://assets/art/ui/ui_timer_danger.png" if left <= 15.0 else "res://assets/art/ui/ui_timer_fill.png")
		if timer_bar.fill_tex != want_fill:
			timer_bar.fill_tex = want_fill
			timer_bar.queue_redraw()
	var boss_visible: bool = bool(sim.boss_spawned) and bool(sim.boss_alive())
	if boss_group != null:
		boss_group.visible = boss_visible
	if boss_visible:
		var b: Dictionary = sim.boss
		boss_bar.set_ratio(float(b["hp"]) / float(b["max_hp"]))
		_set_label(boss_name_label, str(ui_text.get("boss_name", "")))
	_set_label(wave_label, _fmt("boss_label", []) if sim.boss_spawned else _fmt("wave_label", [sim.current_wave_number()]))
	var hint_key := "hint_trust" if sim.trust_on else ("hint_manual" if sim.auto_on else "hint_manual_off")
	_set_label(hint_label, ui_text.get(hint_key, ""))
	_set_button_state("trust", bool(sim.trust_on), ui_text.get("trust_on", "") if sim.trust_on else ui_text.get("trust", ""))
	_set_button_state("auto", bool(sim.auto_on), ui_text.get("auto", "") if sim.auto_on else ui_text.get("manual", ""))
	_set_button_state("speed", float(sim.speed) >= 1.5, ui_text.get("speed_2", "×2") if sim.speed >= 1.5 else ui_text.get("speed_1", "×1"))
	for key in ALLY_KEYS:
		var cv: Dictionary = card_views[key]
		var u: Dictionary = sim.get_ally(key)
		if u.is_empty():
			continue
		var hp_ratio := float(u["hp"]) / float(u["max_hp"])
		(cv["hp"] as MiniBar).set_ratio(hp_ratio, float(u["shield"]) > 0.0)
		var alive := bool(u["alive"])
		var st: Dictionary = sim.skill_state(key)
		var cd := float(st.get("cooldown", 0.0))
		var ratio := float(st.get("ratio", 0.0))
		(cv["cd_ring"] as CdRing).set_ratio(ratio)
		var overlay: ColorRect = cv["overlay"]
		var cd_text: Label = cv["cd_text"]
		if not alive:
			_set_label(cd_text, ui_text.get("down", "倒地"))
			cd_text.add_theme_color_override("font_color", RED)
			overlay.color = Color(0.04, 0.05, 0.06, 0.5)
			(cv["root"] as Control).modulate = Color(0.55, 0.55, 0.6, 1.0)
			(cv["button"] as Button).disabled = false
		else:
			(cv["root"] as Control).modulate = Color.WHITE
			if cd > 0.05:
				_set_label(cd_text, _fmt("cooldown", [int(ceil(cd))]))
				cd_text.add_theme_color_override("font_color", Color(1.0, 0.55, 0.4))
				overlay.color = Color(0.04, 0.05, 0.06, 0.12 + 0.2 * ratio)
			else:
				_set_label(cd_text, ui_text.get("ready", "就绪"))
				cd_text.add_theme_color_override("font_color", MINT)
				overlay.color = Color(0.04, 0.05, 0.06, 0.0)
		if fps_label != null and fps_label.visible:
			_set_label(fps_label, _fmt("fps_format", [int(Engine.get_frames_per_second())]))
	_update_title_best()
	# toast alpha also handled in _tick_view


func _set_label(l: Label, text: String) -> void:
	if l != null and l.text != text:
		l.text = text


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


func _tex(path: String) -> Texture2D:
	if tex_cache.has(path):
		return tex_cache[path]
	var t: Texture2D = load(path)
	tex_cache[path] = t
	return t


func _make_radial_texture() -> Texture2D:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length() / 23.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


func _label(text: String, pos: Vector2, fs: int, color: Color, opts: Dictionary = {}) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", opts.get("font", FONT_BOLD))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", opts.get("outline_color", Color(0.03, 0.03, 0.03, 0.95)))
	l.add_theme_constant_override("outline_size", int(opts.get("outline", 4)))
	l.horizontal_alignment = opts.get("align", HORIZONTAL_ALIGNMENT_LEFT)
	l.vertical_alignment = opts.get("valign", VERTICAL_ALIGNMENT_TOP)
	if opts.has("width"):
		l.size = Vector2(opts["width"], opts.get("height", fs + 18))
		l.set_meta("fixed_width", true)
	else:
		l.set_meta("fixed_width", false)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = int(opts.get("z", 0))
	var parent: Node = opts.get("parent", hud)
	parent.add_child(l)
	return l


func _texrect(path: String, pos: Vector2, size: Vector2, parent: Control = null, z: int = 0) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture = _tex(path)
	r.custom_minimum_size = Vector2.ZERO
	r.size = size
	r.position = pos
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = z
	(parent if parent != null else hud).add_child(r)
	return r
