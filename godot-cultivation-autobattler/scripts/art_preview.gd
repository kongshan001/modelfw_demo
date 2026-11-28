extends Node2D
## 《拾烬行》原创美术预览（T-20261128-002）
## 1080x2400 竖屏布局：顶部 HUD / 中部战斗区 / 战报 + 操作 + 三卡。
## 所有图像来自 assets/art（程序化原创），通过 2048 战斗图集取帧。
## 程序化摆动 + VFX 循环 + 计时/冷却由 t 驱动，截图工具可 set_time() 冻结。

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
const MINT_HI := Color("ceffee")
const VERMILION := Color("d0432b")
const RED := Color("e65b4a")
const DIM := Color("8c8578")

var t := 0.0
var frozen := false

var world: Node2D
var ui: Control
var atlas_tex: Texture2D
var regions: Dictionary = {}
var tex_cache: Dictionary = {}
var units: Array = []
var vfx_nodes: Array = []
var float_defs: Array = []
var float_labels: Array = []
var embers: Array = []
var boss_sprite: Sprite2D
var boss_frames: Array = []
var timer_label: Label
var timer_clip: Control
var timer_inner_w := 0.0
var cd_clip: Control
var cd_label: Label
var cd_overlay: ColorRect
var card2_overlay: ColorRect
var star_text: Label

const ALLY := {
	"shen": {"name": "沈砚秋", "role": "剑修 · 护阵", "lv": 12, "star": 4,
			 "hp": 4200, "hpr": 1.0, "skill": "烬壁", "cd": "就绪", "seed": 0.0,
			 "portrait": "res://assets/art/chars/portrait_shen_512.png",
			 "card": "res://assets/art/ui/ui_card_frame_shen.png", "accent": Color("9ad6d8")},
	"cen": {"name": "岑灼", "role": "符修 · 焚阵", "lv": 11, "star": 3,
			"hp": 2600, "hpr": 0.72, "skill": "流火符", "cd": "6s", "seed": 1.7,
			"portrait": "res://assets/art/chars/portrait_cen_512.png",
			"card": "res://assets/art/ui/ui_card_frame_cen.png", "accent": Color("f27052")},
	"sang": {"name": "桑小满", "role": "药修 · 回春", "lv": 11, "star": 4,
			 "hp": 3000, "hpr": 0.86, "skill": "回春引", "cd": "就绪", "seed": 3.1,
			 "portrait": "res://assets/art/chars/portrait_sang_512.png",
			 "card": "res://assets/art/ui/ui_card_frame_sang.png", "accent": Color("a9be8c")},
}


func _ready() -> void:
	var manifest_text := FileAccess.get_file_as_string("res://assets/art/atlas/manifest.json")
	var m: Dictionary = JSON.parse_string(manifest_text)
	regions = m["atlases"]["battle"]["regions"]
	atlas_tex = load("res://assets/art/atlas/atlas_battle_2048.png")
	_init_ui_layer()
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	_build_background()
	_build_embers()
	_build_boss()
	_build_enemies()
	_build_allies()
	_build_vfx()
	_build_ui()
	_build_floating()
	_update_visuals()
	set_process(true)


func _process(delta: float) -> void:
	if frozen:
		return
	t += delta
	_update_visuals()


func set_time(v: float) -> void:
	t = v
	_update_visuals()


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
func _tex(path: String) -> Texture2D:
	if tex_cache.has(path):
		return tex_cache[path]
	var t2: Texture2D = load(path)
	tex_cache[path] = t2
	return t2


func _atlas_frame(key: String) -> AtlasTexture:
	var r: Array = regions[key]
	var at := AtlasTexture.new()
	at.atlas = atlas_tex
	at.region = Rect2(r[0], r[1], r[2], r[3])
	return at


func _label(text: String, pos: Vector2, fs: int, color: Color, opts: Dictionary = {}) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", opts.get("font", FONT_BOLD))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", opts.get("outline_color", Color(0.03, 0.03, 0.03, 0.95)))
	l.add_theme_constant_override("outline_size", opts.get("outline", 4))
	l.horizontal_alignment = opts.get("align", HORIZONTAL_ALIGNMENT_LEFT)
	l.vertical_alignment = opts.get("valign", VERTICAL_ALIGNMENT_TOP)
	if opts.has("width"):
		l.size = Vector2(opts["width"], opts.get("height", fs + 16))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = opts.get("z", 0)
	(opts.get("parent", ui) as Control).add_child(l)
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
	(parent if parent != null else ui).add_child(r)
	return r


func _colorrect(pos: Vector2, size: Vector2, color: Color, parent: Control = null, z: int = 0) -> ColorRect:
	var c := ColorRect.new()
	c.position = pos
	c.size = size
	c.color = color
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	(parent if parent != null else ui).add_child(c)
	return c


func _bar(frame_path: String, fill_path: String, pos: Vector2, size: Vector2, ratio: float, z: int = 6, shield: bool = false) -> Control:
	var frame := _texrect(frame_path, pos, size, ui, z)
	var inner := Vector2(size.x - 12, size.y - 6)
	var clip := Control.new()
	clip.position = pos + Vector2(6, 3)
	clip.size = Vector2(max(1.0, inner.x * ratio), inner.y)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.z_index = z + 1
	ui.add_child(clip)
	var fill := TextureRect.new()
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.texture = _tex(fill_path)
	fill.custom_minimum_size = Vector2.ZERO
	fill.size = inner
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(fill)
	if shield:
		_texrect("res://assets/art/ui/ui_hp_shield_overlay.png", pos, size, ui, z + 2)
	return clip


# ---------------------------------------------------------------------------
# world
# ---------------------------------------------------------------------------
func _build_background() -> void:
	for i in 3:
		var s := Sprite2D.new()
		s.texture = _tex(["res://assets/art/bg/bg_back.png", "res://assets/art/bg/bg_mid.png",
			"res://assets/art/bg/bg_fg.png"][i])
		s.centered = false
		s.position = Vector2.ZERO
		s.z_index = -10 + i
		world.add_child(s)
		if i == 1:
			s.name = "MidLayer"
		if i == 2:
			s.name = "FgLayer"


func _radial_texture() -> Texture2D:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length() / 23.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


func _build_embers() -> void:
	var tex := _radial_texture()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 22:
		var s := Sprite2D.new()
		s.texture = tex
		s.position = Vector2(rng.randf_range(40, 1040), rng.randf_range(350, 2300))
		var sc := rng.randf_range(0.10, 0.32)
		s.scale = Vector2(sc, sc)
		s.modulate = Color(AMBER_HI if i % 3 else MINT, rng.randf_range(0.25, 0.7))
		s.z_index = -1
		world.add_child(s)
		embers.append({"node": s, "bx": s.position.x, "by": s.position.y,
			"sp": rng.randf_range(9, 26), "ph": rng.randf_range(0, 6.28)})


func _add_unit_sprite(key: String, anim: String, frame: int, pos: Vector2, display_h: float,
		z: int, shadow_w: float, sheet: Texture2D = null, offset_y: float = 0.969) -> Sprite2D:
	var s := Sprite2D.new()
	if sheet == null:
		s.texture = _atlas_frame("%s_%s_%d" % [key, anim, frame])
	else:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(frame * sheet.get_height(), 0, sheet.get_height(), sheet.get_height())
		s.texture = at
	s.centered = false
	var cell := s.texture.get_height()
	s.offset = Vector2(-cell * 0.5, -cell * offset_y)
	s.position = pos
	s.scale = Vector2.ONE * (display_h / cell)
	s.z_index = z
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	world.add_child(s)
	# ground shadow
	var sh := Sprite2D.new()
	sh.texture = _radial_texture()
	sh.position = pos + Vector2(0, -4)
	sh.scale = Vector2(shadow_w / 24.0, shadow_w / 96.0)
	sh.modulate = Color(0, 0, 0, 0.55)
	sh.z_index = z - 1
	world.add_child(sh)
	return s


func _build_allies() -> void:
	var defs := [
		{"key": "shen", "pos": Vector2(430, 1690), "h": 238, "shadow": 150, "z": 40},
		{"key": "cen", "pos": Vector2(650, 1732), "h": 228, "shadow": 130, "z": 39},
		{"key": "sang", "pos": Vector2(540, 1782), "h": 232, "shadow": 142, "z": 41},
	]
	for i in defs.size():
		var d: Dictionary = defs[i]
		var key: String = d["key"]
		var frames := []
		for anim in ["idle", "attack"]:
			var arr := []
			for f in 4:
				arr.append(_atlas_frame("%s_%s_%d" % [key, anim, f]))
			frames.append(arr)
		var s := _add_unit_sprite(key, "idle", 0, d["pos"], d["h"], d["z"], d["shadow"])
		units.append({"node": s, "key": key, "frames": frames,
			"base": d["pos"], "phase": ALLY[key]["seed"], "z": d["z"]})
		# hp bar in UI above the unit
		var bar_pos := Vector2(d["pos"].x - 60, d["pos"].y - 250)
		_bar("res://assets/art/ui/ui_hp_ally_frame.png", "res://assets/art/ui/ui_hp_ally_fill.png",
			bar_pos, Vector2(120, 12), ALLY[key]["hpr"], 30, key == "shen")
	# captain banner above Shen
	_texrect("res://assets/art/ui/ui_captain_banner.png", Vector2(402, 1384), Vector2(56, 56), ui, 31)
	_label("沈砚秋", Vector2(370, 1442), 24, PAPER_HI, {"width": 120, "align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4, "z": 31})


func _build_enemies() -> void:
	var defs := [
		{"key": "gray_nightmare", "pos": Vector2(262, 1120), "h": 224, "shadow": 120},
		{"key": "vein_spider", "pos": Vector2(852, 1150), "h": 196, "shadow": 146},
		{"key": "molten_lizard", "pos": Vector2(666, 1230), "h": 188, "shadow": 155},
		{"key": "charcoal_puppet", "pos": Vector2(382, 1294), "h": 212, "shadow": 112},
	]
	var seconds := {"gray_nightmare": "attack", "vein_spider": "attack",
		"molten_lizard": "attack", "charcoal_puppet": "fuse"}
	for i in defs.size():
		var d: Dictionary = defs[i]
		var key: String = d["key"]
		var frames := []
		for anim in ["idle", seconds[key]]:
			var arr := []
			for f in 4:
				arr.append(_atlas_frame("%s_%s_%d" % [key, anim, f]))
			frames.append(arr)
		var s := _add_unit_sprite(key, "idle", 0, d["pos"], d["h"], 10 + i, d["shadow"])
		units.append({"node": s, "key": key, "frames": frames, "base": d["pos"],
			"phase": i * 0.9, "z": 10 + i})
		_bar("res://assets/art/ui/ui_hp_enemy_frame.png", "res://assets/art/ui/ui_hp_enemy_fill.png",
			Vector2(d["pos"].x - 48, d["pos"].y - 218), Vector2(96, 10), 0.65 - i * 0.08, 5)


func _build_boss() -> void:
	var sheet: Texture2D = load("res://assets/art/boss/boss_chilu_idle_2.png")
	var cast_sheet: Texture2D = load("res://assets/art/boss/boss_chilu_cast_2.png")
	for f in 2:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(f * 768, 0, 768, 768)
		boss_frames.append(at)
		var ac := AtlasTexture.new()
		ac.atlas = cast_sheet
		ac.region = Rect2(f * 768, 0, 768, 768)
		boss_frames.append(ac)
	var s := Sprite2D.new()
	s.texture = boss_frames[0]
	s.centered = false
	s.offset = Vector2(-384, -738)
	s.position = Vector2(540, 958)
	s.scale = Vector2.ONE * (420.0 / 768.0)
	s.z_index = 3
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	world.add_child(s)
	boss_sprite = s
	var sh := Sprite2D.new()
	sh.texture = _radial_texture()
	sh.position = Vector2(540, 954)
	sh.scale = Vector2(13, 4.6)
	sh.modulate = Color(0, 0, 0, 0.6)
	sh.z_index = 2
	world.add_child(sh)


func _build_vfx() -> void:
	var defs := [
		{"name": "sword_arc", "pos": Vector2(352, 1552), "scale": 2.15, "off": 0.0, "alpha": 0.95, "z": 52, "rot": -0.6},
		{"name": "talisman_fire", "pos": Vector2(706, 1188), "scale": 2.5, "off": 0.5, "alpha": 1.0},
		{"name": "heal_petals", "pos": Vector2(640, 1690), "scale": 2.2, "off": 2.0, "alpha": 0.95},
		{"name": "shield_hex", "pos": Vector2(482, 1604), "scale": 1.9, "off": 1.3, "alpha": 0.7},
		{"name": "hit_spark", "pos": Vector2(666, 1188), "scale": 1.7, "off": 3.1, "alpha": 1.0},
		{"name": "death_ember", "pos": Vector2(892, 1300), "scale": 2.0, "off": 4.0, "alpha": 0.95},
		{"name": "warn_circle", "pos": Vector2(540, 1080), "scale": 2.5, "off": 0.0, "alpha": 0.42},
		{"name": "fuse_pulse", "pos": Vector2(382, 1300), "scale": 1.7, "off": 2.6, "alpha": 0.95},
	]
	for d in defs:
		var sheet: Texture2D = load("res://assets/art/vfx/%s_8.png" % d["name"])
		var frames := []
		for f in 8:
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2(f * 256, 0, 256, 256)
			frames.append(at)
		var s := Sprite2D.new()
		s.texture = frames[0]
		s.centered = true
		s.position = d["pos"]
		s.scale = Vector2.ONE * d["scale"]
		s.modulate = Color(1, 1, 1, d["alpha"])
		s.z_index = d.get("z", 50)
		s.rotation = d.get("rot", 0.0)
		world.add_child(s)
		vfx_nodes.append({"node": s, "frames": frames, "off": d["off"], "alpha": d["alpha"],
			"fps": {"sword_arc": 24, "talisman_fire": 20, "heal_petals": 16, "shield_hex": 20,
				"hit_spark": 30, "death_ember": 20, "warn_circle": 10, "fuse_pulse": 12}[d["name"]]})


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------
func _init_ui_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	ui = Control.new()
	ui.name = "UI"
	ui.size = Vector2(W, H)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)


func _build_ui() -> void:
	# dark bottom rail for cards / controls
	var rail := _texrect("res://assets/art/ui/ui_bottom_rail.png", Vector2(0, 1830), Vector2(W, 570), ui, -2)
	rail.modulate = Color(1, 1, 1, 0.95)

	# --- top HUD
	_texrect("res://assets/art/chars/avatar_shen_256.png", Vector2(48, 96), Vector2(96, 96), ui, 4)
	_texrect("res://assets/art/boss/boss_chilu_avatar_256.png", Vector2(936, 96), Vector2(96, 96), ui, 4)
	_texrect("res://assets/art/ui/ui_chip_realm.png", Vector2(160, 96), Vector2(190, 56), ui, 3)
	_label("炼气七层", Vector2(168, 110), 28, PAPER_HI, {"width": 174, "align": HORIZONTAL_ALIGNMENT_CENTER, "z": 4})
	_label("战力 ", Vector2(160, 160), 24, DIM, {"z": 4})
	_label("12,480", Vector2(214, 154), 34, AMBER_HI, {"z": 4})
	_texrect("res://assets/art/ui/ui_chip_enemy.png", Vector2(700, 96), Vector2(236, 56), ui, 3)
	_label("蚀灵 · 炼气六层", Vector2(706, 110), 24, Color("d8cfe0"), {"width": 224,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "z": 4})
	_label("战力 ", Vector2(700, 160), 24, DIM, {"z": 4})
	_label("9,760", Vector2(754, 154), 34, Color("e6c4ac"), {"z": 4})

	# stage plaque
	_texrect("res://assets/art/ui/ui_plaque_stage.png", Vector2(380, 80), Vector2(320, 142), ui, 3)
	_label("1-7", Vector2(380, 96), 64, AMBER_HI, {"font": FONT_SERIF, "width": 320,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 6, "z": 4})
	_label("长明炉道", Vector2(380, 176), 26, PAPER, {"width": 320,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "z": 4})

	# furnace timer gauge
	_texrect("res://assets/art/ui/ui_timer_frame.png", Vector2(390, 238), Vector2(300, 22), ui, 4)
	timer_inner_w = 300 - 16
	timer_clip = Control.new()
	timer_clip.position = Vector2(398, 245)
	timer_clip.size = Vector2(timer_inner_w, 8)
	timer_clip.clip_contents = true
	timer_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_clip.z_index = 5
	ui.add_child(timer_clip)
	var fill := TextureRect.new()
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.texture = _tex("res://assets/art/ui/ui_timer_fill.png")
	fill.custom_minimum_size = Vector2.ZERO
	fill.size = Vector2(timer_inner_w, 8)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_clip.add_child(fill)
	timer_label = _label("01:18", Vector2(390, 254), 32, PAPER_HI, {"width": 300,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "z": 5})

	# boss hp (visible for the preview; engine hides until spawn)
	_label("噬脉傀 · 赤炉", Vector2(280, 304), 24, Color("e8c9b4"), {"width": 520,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "z": 5})
	_bar("res://assets/art/ui/ui_hp_boss_frame.png", "res://assets/art/ui/ui_hp_boss_fill.png",
		Vector2(280, 336), Vector2(520, 18), 0.68, 5)

	# --- battle report
	_texrect("res://assets/art/ui/ui_report_strip.png", Vector2(48, 1840), Vector2(984, 100), ui, 6)
	_texrect("res://assets/art/ui/ui_seal_captain.png", Vector2(64, 1856), Vector2(48, 48), ui, 7)
	_label("岑灼 · 流火符 击破 灰魇 ×2", Vector2(132, 1866), 30, PAPER_HI, {"z": 7})
	_label("第 3 波 · 长明炉道", Vector2(700, 1874), 24, DIM, {"width": 300,
		"align": HORIZONTAL_ALIGNMENT_RIGHT, "z": 7})

	# --- controls
	_button("res://assets/art/ui/ui_button_trust_off.png", "res://assets/art/ui/icons/trust.png",
		"托管", Vector2(48, 1950), Vector2(120, 88), PAPER_HI, false)
	_label("自动 · 手动点卡", Vector2(190, 1974), 24, Color(1, 0.79, 0.44, 0.75), {"z": 7})
	_button("res://assets/art/ui/ui_button_auto_on.png", "res://assets/art/ui/icons/auto.png",
		"自动", Vector2(700, 1950), Vector2(120, 88), Color("1e140c"), true)
	_button("res://assets/art/ui/ui_button_speed_2.png", "res://assets/art/ui/icons/speed.png",
		"×2", Vector2(832, 1950), Vector2(112, 88), Color("1e140c"), true)
	_button("res://assets/art/ui/ui_button_back.png", "res://assets/art/ui/icons/back.png",
		"返回", Vector2(944, 1950), Vector2(88, 88), PAPER_HI, false)

	# --- cards
	_card("shen", 62, 0)
	_card("cen", 390, 1)
	_card("sang", 718, 2)


func _button(bg: String, icon: String, text: String, pos: Vector2, size: Vector2,
		ink: Color, on: bool) -> void:
	_texrect(bg, pos, size, ui, 7)
	_texrect(icon, pos + Vector2(10, 12), Vector2(44, 44), ui, 8)
	_label(text, pos + Vector2(52, 22), 28, ink, {"width": size.x - 58,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 0 if on else 4, "z": 8})


func _card(key: String, x: float, idx: int) -> void:
	var d: Dictionary = ALLY[key]
	var y := 2050.0
	_texrect(d["card"], Vector2(x, y), Vector2(300, 260), ui, 12)
	_texrect("res://assets/art/ui/ui_portrait_frame.png", Vector2(x + 10, y + 48),
		Vector2(118, 118), ui, 13)
	_texrect(d["portrait"], Vector2(x + 18, y + 56), Vector2(102, 102), ui, 20)
	_label(d["name"], Vector2(x + 136, y + 54), 30, PAPER_HI, {"z": 15})
	_label(d["role"], Vector2(x + 136, y + 92), 21, Color(0.78, 0.75, 0.68, 1.0), {"z": 15})
	_label("Lv %d" % d["lv"], Vector2(x + 136, y + 118), 24, AMBER_HI, {"z": 15})
	for i in 5:
		var star_path := "res://assets/art/ui/ui_star_on.png" if i < int(d["star"]) else "res://assets/art/ui/ui_star_off.png"
		_texrect(star_path, Vector2(x + 136 + i * 21, y + 150), Vector2(20, 20), ui, 15)
	_bar("res://assets/art/ui/ui_hp_ally_frame.png", "res://assets/art/ui/ui_hp_ally_fill.png",
		Vector2(x + 124, y + 170), Vector2(160, 14), d["hpr"], 15, false)
	var skill_icon: String = {"shen": "guard", "cen": "talisman", "sang": "heal"}[key]
	_texrect("res://assets/art/ui/icons/%s.png" % skill_icon, Vector2(x + 18, y + 188),
		Vector2(50, 50), ui, 15)
	_texrect("res://assets/art/ui/ui_cd_ring.png", Vector2(x + 14, y + 184), Vector2(58, 58), ui, 16)
	_label(d["skill"], Vector2(x + 80, y + 188), 20, PAPER, {"z": 15})
	_label(("就绪" if key != "cen" else "冷却 6s"), Vector2(x + 80, y + 214), 18,
		(MINT if key != "cen" else Color(1.0, 0.55, 0.4, 1.0)), {"z": 15})
	if key == "shen":
		_texrect("res://assets/art/ui/ui_seal_captain.png", Vector2(x + 12, y + 14), Vector2(50, 50), ui, 21)
	if key == "cen":
		card2_overlay = _colorrect(Vector2(x + 8, y + 44), Vector2(284, 208),
			Color(0.04, 0.05, 0.06, 0.42), ui, 17)
		cd_label = _label("冷却 6s", Vector2(x + 80, y + 214), 18, Color(1.0, 0.55, 0.4, 1.0), {"z": 18})
		_colorrect(Vector2(x + 14, y + 184), Vector2(58, 58), Color(0.05, 0.06, 0.07, 0.46), ui, 17)


func _build_floating() -> void:
	float_defs = [
		{"text": "520", "pos": Vector2(478, 1018), "fs": 54, "col": AMBER, "ph": 0.0, "rise": 52},
		{"text": "180", "pos": Vector2(216, 1044), "fs": 46, "col": PAPER_HI, "ph": 0.32, "rise": 48},
		{"text": "420", "pos": Vector2(724, 1102), "fs": 54, "col": Color("f2a33c"), "ph": 0.64, "rise": 54},
		{"text": "700", "pos": Vector2(640, 1536), "fs": 40, "col": MINT, "ph": 0.96, "rise": 44},
		{"text": "320", "pos": Vector2(300, 1350), "fs": 40, "col": RED, "ph": 1.28, "rise": 40},
	]
	for d in float_defs:
		var l := _label(d["text"], d["pos"], d["fs"], d["col"], {"width": 120,
			"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 6, "z": 60})
		float_labels.append(l)


# ---------------------------------------------------------------------------
# animation
# ---------------------------------------------------------------------------
func _update_visuals() -> void:
	# background soft drift
	var mid := world.get_node_or_null("MidLayer") as Sprite2D
	if mid:
		mid.position = Vector2(sin(t * 0.18) * 4.0, sin(t * 0.13 + 1.0) * 3.0)
	var fg := world.get_node_or_null("FgLayer") as Sprite2D
	if fg:
		fg.position = Vector2(sin(t * 0.26 + 2.0) * 6.0, 0)
	# embers rise
	for e in embers:
		var n: Sprite2D = e["node"]
		var y := fmod((e["by"] - t * e["sp"] - 340.0), 1960.0) + 340.0
		n.position = Vector2(e["bx"] + sin(t * 0.6 + e["ph"]) * 14.0, y)
		n.modulate.a = 0.25 + 0.35 * (0.5 + 0.5 * sin(t * 2.0 + e["ph"]))
	# units: idle bob + attack pulse
	for u in units:
		var n: Sprite2D = u["node"]
		var ph: float = fmod(t + u["phase"], 3.4)
		var attacking := ph < 0.55
		var fr := 0
		if attacking:
			fr = int(ph / 0.1375) % 4
			n.texture = u["frames"][1][fr]
		else:
			fr = int(t * 7.0 + u["phase"] * 3.0) % 4
			n.texture = u["frames"][0][fr]
		var bob := sin(t * 2.1 + u["phase"]) * 2.5
		var rot := sin(t * 1.7 + u["phase"]) * 0.012
		n.position = Vector2(u["base"].x, u["base"].y + bob)
		n.rotation = rot
		n.z_index = u["z"]
	# boss
	if boss_sprite:
		var casting := fmod(t, 7.0) < 1.6
		var f := int(t * 3.0) % 2
		boss_sprite.texture = boss_frames[(2 if casting else 0) + f]
		var k := 1.0 + sin(t * 1.2) * 0.006
		boss_sprite.scale = Vector2(420.0 / 768.0 * k, 420.0 / 768.0 * k)
	# vfx frames
	for v in vfx_nodes:
		var n: Sprite2D = v["node"]
		var fr := int((t + v["off"]) * v["fps"]) % 8
		n.texture = v["frames"][fr]
		var pulse := 0.85 + 0.15 * sin(t * 3.0 + v["off"])
		n.modulate = Color(1, 1, 1, v["alpha"] * pulse)
	# timer
	if timer_clip and timer_label:
		var rem := 90.0 - fmod(t * 2.0, 26.0)
		timer_clip.size.x = timer_inner_w * (rem / 90.0)
		var secs := int(rem)
		timer_label.text = "%02d:%02d" % [int(secs / 60.0), secs % 60]
		timer_label.add_theme_color_override("font_color", PAPER_HI if rem > 15 else RED)
	# card cooldown
	if cd_label:
		var cd := fmod(t, 9.0)
		var left := 9.0 - cd
		cd_label.text = "冷却 %ds" % int(ceil(left))
		if cd_overlay:
			cd_overlay.color.a = 0.14 + 0.16 * (left / 9.0)
	# floating damage numbers: always readable in the art preview, gentle bob
	for i in float_labels.size():
		var d: Dictionary = float_defs[i]
		var l: Label = float_labels[i]
		l.visible = true
		l.position = d["pos"] + Vector2(0, -10.0 - 6.0 * sin(t * 2.2 + d["ph"]))
		l.modulate.a = 0.92
		l.scale = Vector2.ONE
