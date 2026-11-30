extends Node2D
## 《拾烬行 · 回焰坪》美术/UI 预览（T-20261129-008）
##
## STOP: this is an ART PREVIEW. It contains no gameplay, no state, no clicks.
## Interactions / values / sheets / save are T-20261129-009 (game-engineer).
## Assets are original procedural art from tools/art_gen/; see docs/ART_MANIFEST.md.

const ART := "res://assets/art/"
const FONT_SERIF: Font = preload("res://assets/fonts/NotoSerifSC-Bold.otf")
const FONT_SERIF_BLACK: Font = preload("res://assets/fonts/NotoSerifSC-Black.otf")
const FONT_SANS: Font = preload("res://assets/fonts/NotoSansSC-Regular.otf")
const FONT_SANS_B: Font = preload("res://assets/fonts/NotoSansSC-Bold.otf")

const DESIGN := Vector2(1080, 2400)
const CHAR_SCALE := 0.5
const CHAR_CENTER_Y := -124.0   # 400x520 frame, feet at design y=248 -> display foot offset 6

const BUILDINGS := [
	{"id": "chengjin", "path": "build/bld_chengjin_idle.png", "feet": Vector2(540, 790),
	 "shadow": "build/bld_chengjin_shadow.png"},
	{"id": "danfang", "path": "build/bld_danfang_idle.png", "feet": Vector2(240, 1250),
	 "shadow": "build/bld_danfang_shadow.png"},
	{"id": "lifeng", "path": "build/bld_lifeng_idle.png", "feet": Vector2(840, 1320),
	 "shadow": "build/bld_lifeng_shadow.png"},
	{"id": "qingwu", "path": "build/bld_qingwu_idle.png", "feet": Vector2(250, 1690),
	 "shadow": "build/bld_qingwu_shadow.png"},
	{"id": "guishan", "path": "build/bld_guishan_idle.png", "feet": Vector2(840, 1700),
	 "shadow": "build/bld_guishan_shadow.png"},
]

const NPCS := [
	{"id": "shen", "name": "沈砚秋", "feet": Vector2(360, 1040), "phase": 0.0},
	{"id": "sang", "name": "桑小满", "feet": Vector2(270, 1460), "phase": 0.9},
	{"id": "cen", "name": "岑灼", "feet": Vector2(860, 1435), "phase": 1.7},
	{"id": "tao", "name": "陶九", "feet": Vector2(110, 1310), "phase": 2.4},
	# T-009 retry: 顾/柳 were at x=1010 (200px-wide sprite -> 30px clipped past
	# the 1080 edge). Pull them inside; 阿萤 moves right so her nameplate no
	# longer floats over the unlabelled player at (540,1580).
	{"id": "gu", "name": "顾砺", "feet": Vector2(965, 1530), "phase": 0.4},
	{"id": "lu", "name": "陆青禾", "feet": Vector2(350, 1710), "phase": 1.2},
	{"id": "ying", "name": "阿萤", "feet": Vector2(660, 1885), "phase": 2.1},
	{"id": "liu", "name": "柳渡", "feet": Vector2(955, 1890), "phase": 2.8},
]

const PROPS := [
	{"path": "props/prop_tree_chunju.png", "feet": Vector2(24, 1040), "s": 0.55},
	{"path": "props/prop_tree_chunju.png", "feet": Vector2(1046, 1070), "s": 0.52, "flip": true},
	{"path": "props/prop_bamboo.png", "feet": Vector2(34, 1570), "s": 0.52},
	{"path": "props/prop_hydrangea.png", "feet": Vector2(420, 1545), "s": 0.62},
	{"path": "props/prop_rock.png", "feet": Vector2(740, 1555), "s": 0.56},
	{"path": "props/prop_stone_lantern.png", "feet": Vector2(300, 1040), "s": 0.74},
	{"path": "props/prop_incense_burner.png", "feet": Vector2(655, 980), "s": 0.78},
	{"path": "props/prop_water_vat.png", "feet": Vector2(322, 1198), "s": 0.74},
	{"path": "props/prop_herb_tray.png", "feet": Vector2(172, 1600), "s": 0.78},
	{"path": "props/prop_broom.png", "feet": Vector2(138, 1318), "s": 0.68},
	{"path": "props/prop_lantern_string.png", "feet": Vector2(60, 1120), "s": 0.46},
	{"path": "props/prop_grass_tuft.png", "feet": Vector2(620, 1160), "s": 0.78},
	{"path": "props/prop_grass_tuft.png", "feet": Vector2(288, 1500), "s": 0.78},
	{"path": "props/prop_grass_tuft.png", "feet": Vector2(950, 1620), "s": 0.78},
	{"path": "props/prop_grass_tuft.png", "feet": Vector2(118, 1770), "s": 0.78},
	{"path": "props/prop_wood_pile.png", "feet": Vector2(982, 1452), "s": 0.68},
	{"path": "props/prop_stone_basin.png", "feet": Vector2(966, 1580), "s": 0.74},
	{"path": "props/prop_firewood_basket.png", "feet": Vector2(110, 1260), "s": 0.68},
]

var t := 0.0
var manual_time := false
var world: Node2D
var fx: Node2D
var hud: CanvasLayer
var motes: Motes
var add_mat: CanvasItemMaterial
var tex_cache: Dictionary = {}

var npcs: Array = []
var kois: Array = []
var glows: Array = []
var flame: AnimatedSprite2D
var smoke: AnimatedSprite2D
var smoke2: AnimatedSprite2D
var ripple_a: AnimatedSprite2D
var ripple_b: AnimatedSprite2D
var lingchao: AnimatedSprite2D
var sparkle_claim: AnimatedSprite2D
var claim_group: Node2D
var claim_home_y := 0.0

var fps_label: Label
var fps_t := 0.0
var fps_frames := 0


class Motes extends Node2D:
	var tex_leaf: Texture2D
	var tex_ember: Texture2D
	var tex_glint: Texture2D
	var t := 0.0

	func _draw() -> void:
		# falling leaves (deterministic, 12)
		for i in 12:
			var speed := 24.0 + fmod(float(i) * 17.0, 22.0)
			var x0 := fmod(float(i) * 197.0 + 40.0, 1080.0)
			var y := 560.0 + fmod(t * speed + float(i) * 211.0, 1320.0)
			var x := x0 + sin(t * 0.7 + float(i) * 1.7) * 46.0
			var s := 0.20 + fmod(float(i) * 0.13, 0.16)
			var rot := t * (0.7 + fmod(float(i) * 0.11, 0.9)) + float(i)
			var a := 0.55 + 0.25 * sin(t * 1.3 + float(i))
			draw_set_transform(Vector2(x, y), rot, Vector2(s, s))
			draw_texture(tex_leaf, -tex_leaf.get_size() * 0.5,
				Color(1.0, 0.98, 0.9, a))
		# rising embers near the lamp + dan furnace (20)
		for i in 20:
			var lamp := i < 13
			var bx := 540.0 if lamp else 330.0
			var by := 1250.0 if lamp else 1100.0
			var ph := fmod(t * (18.0 + fmod(float(i) * 3.1, 12.0)) + float(i) * 37.0, 170.0)
			var x := bx + sin(t * 1.4 + float(i) * 2.3) * (26.0 if lamp else 18.0)
			var y := by - ph
			var s := 0.10 + fmod(float(i) * 0.031, 0.08)
			var a := 0.45 * (1.0 - ph / 170.0) * (0.7 + 0.3 * sin(t * 5.0 + float(i)))
			draw_set_transform(Vector2(x, y), 0.0, Vector2(s, s))
			draw_texture(tex_ember, -tex_ember.get_size() * 0.5,
				Color(1.0, 0.9, 0.7, a))
		# pond glints (10)
		for i in 10:
			var ang := float(i) * 0.63 + t * 0.12
			var rr := 110.0 + fmod(float(i) * 47.0, 120.0)
			var x := 540.0 + cos(ang) * rr
			var y := 1360.0 + sin(ang) * rr * 0.43
			var a: float = 0.10 + 0.18 * max(0.0, sin(t * 1.7 + float(i) * 1.9))
			var s := 0.05 + fmod(float(i) * 0.013, 0.03)
			draw_set_transform(Vector2(x, y), 0.0, Vector2(s, s))
			draw_texture(tex_glint, -tex_glint.get_size() * 0.5,
				Color(1.0, 0.95, 0.8, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	add_mat = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_build_world()
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	_build_fps_label()
	_update_visuals()
	set_process(true)


func _process(delta: float) -> void:
	fps_frames += 1
	fps_t += delta
	if fps_t >= 0.5:
		if fps_label.visible:
			fps_label.text = "FPS %d · draw %d" % [Engine.get_frames_per_second(),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
		fps_frames = 0
		fps_t = 0.0
	if manual_time:
		return
	t += delta
	_update_visuals()


func set_time(v: float) -> void:
	manual_time = true
	t = v
	_update_visuals()


func set_live(v: bool) -> void:
	manual_time = not v


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		fps_label.visible = not fps_label.visible


func _build_fps_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	fps_label = Label.new()
	fps_label.position = Vector2(24, 30)
	fps_label.add_theme_font_override("font", FONT_SANS_B)
	fps_label.add_theme_font_size_override("font_size", 26)
	fps_label.add_theme_color_override("font_color", Color("f2c98a"))
	fps_label.add_theme_color_override("font_outline_color", Color("1c2422"))
	fps_label.add_theme_constant_override("outline_size", 6)
	fps_label.visible = false
	layer.add_child(fps_label)


func _tex(path: String) -> Texture2D:
	if tex_cache.has(path):
		return tex_cache[path]
	var t2: Texture2D = load(ART + path)
	tex_cache[path] = t2
	return t2


func _frames(paths: Array, fps: float) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.set_animation_speed("default", fps)
	sf.set_animation_loop("default", true)
	for p in paths:
		sf.add_frame("default", _tex(p))
	return sf


func _holder(feet: Vector2, z: int = 0) -> Node2D:
	var h := Node2D.new()
	h.position = feet
	h.z_index = z
	world.add_child(h)
	return h


func _bottom_sprite(parent: Node2D, path: String, scale: float = 0.5, z: int = 0) -> Sprite2D:
	var tex := _tex(path)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = true
	s.scale = Vector2(scale, scale)
	s.position = Vector2(0, -tex.get_height() * scale * 0.5)
	s.z_index = z
	parent.add_child(s)
	return s


func _center_sprite(parent: Node2D, path: String, scale: float = 0.5, z: int = 0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _tex(path)
	s.centered = true
	s.scale = Vector2(scale, scale)
	s.z_index = z
	parent.add_child(s)
	return s


func _label(text: String, fnt: Font, fs: int, color: Color,
		outline: Color = Color(0, 0, 0, 0), outline_size: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", fnt)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	if outline_size > 0:
		l.add_theme_color_override("font_outline_color", outline)
		l.add_theme_constant_override("outline_size", outline_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _add_plate_label(parent: Node2D, text: String, pos: Vector2, width: float,
		height: float, fs: int, ink: Color = Color("1c2422")) -> Node2D:
	var tag := Node2D.new()
	tag.position = pos
	parent.add_child(tag)
	var plate := Sprite2D.new()
	plate.texture = _tex("ui/ui_nameplate_paper.png")
	plate.centered = true
	plate.scale = Vector2(width / 128.0, height / 64.0)
	tag.add_child(plate)
	var l := _label(text, FONT_SERIF, fs, ink)
	l.position = Vector2(-width * 0.5, -height * 0.5)
	l.size = Vector2(width, height)
	tag.add_child(l)
	return tag


func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)

	# ground
	var g := Node2D.new()
	g.position = Vector2(0, 0)
	g.z_index = -30
	world.add_child(g)
	var bg := Sprite2D.new()
	bg.texture = _tex("bg/bg_plaza_1080x2400.png")
	bg.centered = false
	bg.position = Vector2.ZERO
	g.add_child(bg)

	# pond (ground-level)
	var pond_h := _holder(Vector2(540, 1360), -20)
	_center_sprite(pond_h, "build/bld_koipond.png", 0.5, 0)

	# building shadows
	var shadows := Node2D.new()
	shadows.name = "Shadows"
	shadows.z_index = -14
	world.add_child(shadows)
	for b in BUILDINGS:
		var sh := Sprite2D.new()
		sh.texture = _tex(b["shadow"])
		sh.centered = true
		sh.scale = Vector2(0.5, 0.5)
		sh.position = Vector2(b["feet"].x, b["feet"].y + 6)
		shadows.add_child(sh)

	# buildings + plaques
	var hall_holder: Node2D = null
	var dan_holder: Node2D = null
	for b in BUILDINGS:
		var holder := _holder(b["feet"], 0)
		_bottom_sprite(holder, b["path"], 0.5)
		if b["id"] == "chengjin":
			hall_holder = holder
		if b["id"] == "danfang":
			dan_holder = holder
		if b["id"] == "guishan":
			var gl := _label("归山渡", FONT_SERIF, 24, Color("d9a441"),
				Color("1c2422"), 3)
			gl.position = Vector2(-70, -126)
			gl.size = Vector2(140, 34)
			holder.add_child(gl)
	if hall_holder != null:
		var hl := _label("承烬殿", FONT_SERIF_BLACK, 32, Color("f7d185"),
			Color("1c2422"), 3)
		hl.position = Vector2(-100, -171)
		hl.size = Vector2(200, 40)
		hall_holder.add_child(hl)

	# props
	for p in PROPS:
		var ph := _holder(p["feet"], 0)
		var spr := _bottom_sprite(ph, p["path"], p.get("s", 0.7))
		if p.get("flip", false):
			spr.flip_h = true

	# NPCs + nameplates
	for n in NPCS:
		var holder := _holder(n["feet"], 0)
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = _frames([
			"chars/%s_idle_01.png" % n["id"], "chars/%s_idle_02.png" % n["id"],
			"chars/%s_idle_03.png" % n["id"], "chars/%s_idle_04.png" % n["id"]], 5.0)
		spr.centered = true
		spr.scale = Vector2(CHAR_SCALE, CHAR_SCALE)
		spr.position = Vector2(0, CHAR_CENTER_Y)
		holder.add_child(spr)
		# contact shadow
		var sh := Sprite2D.new()
		sh.texture = _tex("fx/fx_shadow_char.png")
		sh.centered = true
		sh.scale = Vector2(0.75, 0.75)
		sh.position = Vector2(0, -2)
		sh.z_index = -1
		holder.add_child(sh)
		# nameplate
		var plate := _add_plate_label(holder, n["name"], Vector2(0, -274.0),
			148.0, 38.0, 26)
		plate.z_index = 3
		npcs.append({"spr": spr, "phase": n["phase"]})

	# player (fixed, visual only)
	var ph2 := _holder(Vector2(540, 1580), 0)
	var ps := AnimatedSprite2D.new()
	ps.sprite_frames = _frames(["chars/player_idle_01.png", "chars/player_idle_02.png",
		"chars/player_idle_03.png", "chars/player_idle_04.png"], 5.0)
	ps.centered = true
	ps.scale = Vector2(CHAR_SCALE, CHAR_SCALE)
	ps.position = Vector2(0, CHAR_CENTER_Y)
	ph2.add_child(ps)
	var psh := Sprite2D.new()
	psh.texture = _tex("fx/fx_shadow_char.png")
	psh.centered = true
	psh.scale = Vector2(0.75, 0.75)
	psh.position = Vector2(0, -2)
	psh.z_index = -1
	ph2.add_child(psh)
	# jade "you are here" ring (visual only; no click)
	var ring := Line2D.new()
	var rpts: PackedVector2Array = PackedVector2Array()
	for i in 33:
		var aa := TAU * float(i) / 32.0
		rpts.append(Vector2(cos(aa) * 86.0, sin(aa) * 24.0))
	ring.points = rpts
	ring.width = 4.0
	ring.default_color = Color(0.78, 0.95, 0.86, 0.75)
	ring.position = Vector2(0, -6)
	ring.z_index = -1
	ph2.add_child(ring)
	var rglow := Sprite2D.new()
	rglow.texture = _tex("fx/fx_glow_jade.png")
	rglow.centered = true
	rglow.scale = Vector2(0.46, 0.16)
	rglow.position = Vector2(0, -6)
	rglow.modulate = Color(1, 1, 1, 0.30)
	rglow.material = add_mat
	rglow.z_index = -2
	ph2.add_child(rglow)
	npcs.append({"spr": ps, "phase": 0.6})

	# lamp + flame
	var lamp := _holder(Vector2(540, 1380), 0)
	_bottom_sprite(lamp, "build/bld_lamp_base.png", 0.5)
	flame = AnimatedSprite2D.new()
	flame.sprite_frames = _frames(["fx/vfx_flame_01.png", "fx/vfx_flame_02.png",
		"fx/vfx_flame_03.png", "fx/vfx_flame_04.png"], 9.0)
	flame.centered = true
	flame.scale = Vector2(0.5, 0.5)
	flame.position = Vector2(0, -150)
	lamp.add_child(flame)

	# garden smoke at the dan furnace
	smoke = AnimatedSprite2D.new()
	smoke.sprite_frames = _frames(["fx/vfx_smoke_01.png", "fx/vfx_smoke_02.png",
		"fx/vfx_smoke_03.png", "fx/vfx_smoke_04.png", "fx/vfx_smoke_05.png",
		"fx/vfx_smoke_06.png", "fx/vfx_smoke_07.png", "fx/vfx_smoke_08.png"], 5.0)
	smoke.centered = true
	smoke.scale = Vector2(0.62, 0.62)
	smoke.position = Vector2(46, -140)
	smoke.modulate = Color(1, 1, 1, 0.66)
	dan_holder.add_child(smoke)
	# second smoke: courtyard incense burner
	smoke2 = AnimatedSprite2D.new()
	smoke2.sprite_frames = smoke.sprite_frames
	smoke2.centered = true
	smoke2.scale = Vector2(0.42, 0.42)
	smoke2.position = Vector2(430, 818)
	smoke2.modulate = Color(1, 1, 1, 0.44)
	smoke2.z_index = 2
	world.add_child(smoke2)

	# koi
	var koi_colors := ["gold", "gold", "gold", "white", "white", "ink", "ink"]
	var koi_params := [
		{"rx": 168, "ry": 70, "ph": 0.2, "sp": 0.22},
		{"rx": 120, "ry": 48, "ph": 2.1, "sp": 0.17},
		{"rx": 205, "ry": 78, "ph": 3.6, "sp": 0.14},
		{"rx": 145, "ry": 55, "ph": 4.7, "sp": 0.24},
		{"rx": 190, "ry": 66, "ph": 1.4, "sp": 0.19},
		{"rx": 100, "ry": 40, "ph": 5.5, "sp": 0.26},
		{"rx": 220, "ry": 84, "ph": 0.9, "sp": 0.12},
	]
	for i in 7:
		var col: String = koi_colors[i]
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = _frames(["fx/koi_%s_01.png" % col, "fx/koi_%s_02.png" % col,
			"fx/koi_%s_03.png" % col, "fx/koi_%s_04.png" % col], 6.0)
		spr.centered = true
		spr.scale = Vector2(0.6, 0.6)
		spr.z_index = -18
		spr.modulate = Color(1, 1, 1, 0.92)
		world.add_child(spr)
		kois.append({"spr": spr, "p": koi_params[i]})

	# water ripples / lingchao ring
	ripple_a = _add_fx_anim(["fx/vfx_ripple_01.png", "fx/vfx_ripple_02.png",
		"fx/vfx_ripple_03.png", "fx/vfx_ripple_04.png", "fx/vfx_ripple_05.png",
		"fx/vfx_ripple_06.png"], Vector2(425, 1440), 0.55, 1, -17)
	ripple_b = _add_fx_anim(["fx/vfx_ripple_01.png", "fx/vfx_ripple_02.png",
		"fx/vfx_ripple_03.png", "fx/vfx_ripple_04.png", "fx/vfx_ripple_05.png",
		"fx/vfx_ripple_06.png"], Vector2(635, 1395), 0.42, 3.2, -17)
	lingchao = _add_fx_anim(["fx/vfx_lingchao_01.png", "fx/vfx_lingchao_02.png",
		"fx/vfx_lingchao_03.png", "fx/vfx_lingchao_04.png", "fx/vfx_lingchao_05.png",
		"fx/vfx_lingchao_06.png"], Vector2(540, 1360), 0.58, 0, -16)
	ripple_a.material = add_mat
	ripple_b.material = add_mat
	lingchao.material = add_mat

	# claim overlay + tag + sparkle (hall)
	if hall_holder != null:
		claim_group = Node2D.new()
		hall_holder.add_child(claim_group)
		var ov := Sprite2D.new()
		ov.texture = _tex("build/bld_chengjin_state_claim.png")
		ov.centered = true
		ov.scale = Vector2(0.5, 0.5)
		ov.position = Vector2(0, -210)
		claim_group.add_child(ov)
		var tag := _add_plate_label(claim_group, "可领取", Vector2(0, -55), 132.0, 38.0,
			26, Color("6b3f12"))
		tag.z_index = 2
		claim_home_y = claim_group.position.y
	sparkle_claim = _add_fx_anim(["fx/vfx_sparkle_01.png", "fx/vfx_sparkle_02.png",
		"fx/vfx_sparkle_03.png", "fx/vfx_sparkle_04.png", "fx/vfx_sparkle_05.png",
		"fx/vfx_sparkle_06.png"], Vector2(474, 720), 0.5, 0, 6)
	sparkle_claim.material = add_mat

	# additive glows
	fx = Node2D.new()
	fx.name = "FX"
	fx.z_index = 30
	add_child(fx)
	_add_glow("fx/fx_glow_warm.png", Vector2(540, 1238), 1.05, 0.36, 0.4)
	_add_glow("fx/fx_glow_jade.png", Vector2(540, 1360), 2.85, 0.12, 1.0)
	_add_glow("fx/fx_glow_warm.png", Vector2(332, 1130), 0.72, 0.22, 2.1)
	_add_glow("fx/fx_glow_jade.png", Vector2(840, 1728), 0.85, 0.15, 2.7)
	_add_glow("fx/fx_glow_warm.png", Vector2(480, 714), 0.55, 0.28, 1.6)

	# motes (one CanvasItem; deterministic draw)
	motes = Motes.new()
	motes.tex_leaf = _tex("fx/vfx_leaf_01.png")
	motes.tex_ember = _tex("fx/vfx_ember_02.png")
	motes.tex_glint = _tex("fx/fx_glow_paper.png")
	motes.z_index = 40
	add_child(motes)


func _add_fx_anim(paths: Array, pos: Vector2, scale: float, phase: float,
		z: int = 6) -> AnimatedSprite2D:
	var a := AnimatedSprite2D.new()
	a.sprite_frames = _frames(paths, 10.0)
	a.centered = true
	a.scale = Vector2(scale, scale)
	a.position = pos
	a.z_index = z
	a.modulate = Color(1, 1, 1, 0.8)
	a.set_meta("phase", phase)
	add_child(a)
	return a


func _add_glow(path: String, pos: Vector2, scale: float, alpha: float, phase: float) -> void:
	var s := Sprite2D.new()
	s.texture = _tex(path)
	s.centered = true
	s.position = pos
	s.scale = Vector2(scale, scale)
	s.modulate = Color(1, 1, 1, alpha)
	s.material = add_mat
	fx.add_child(s)
	glows.append({"s": s, "base": alpha, "phase": phase})


func _frame_anim(a: AnimatedSprite2D, fps: float, phase: float = 0.0) -> void:
	if a == null or a.sprite_frames == null:
		return
	var n := a.sprite_frames.get_frame_count("default")
	if n <= 0:
		return
	a.frame = int(fmod(t * fps + phase * 3.0, float(n)))


func _update_visuals() -> void:
	# NPC / player idle frames
	for n in npcs:
		var spr: AnimatedSprite2D = n["spr"]
		if spr == null:
			continue
		var nfr := spr.sprite_frames.get_frame_count("default")
		spr.frame = int(fmod(t * 5.0 + float(n["phase"]) * 2.3, float(nfr)))
	# koi orbits
	for k in kois:
		var p: Dictionary = k["p"]
		var a: float = p["ph"] + t * p["sp"]
		var rx: float = p["rx"]
		var ry: float = p["ry"]
		var x := 540.0 + cos(a) * rx
		var y := 1360.0 + sin(a) * ry
		var spr: AnimatedSprite2D = k["spr"]
		spr.position = Vector2(x, y)
		var dx := -sin(a)
		spr.flip_h = dx > 0.0
		spr.frame = int(fmod(t * 6.0 + p["ph"] * 2.0, 4.0))
	# flame / smoke
	_frame_anim(flame, 9.0)
	_frame_anim(smoke, 5.0)
	_frame_anim(smoke2, 4.2, 0.7)
	# ripples: loop every 4.5s, visible in the first 1.2s
	for pair in [[ripple_a, 0.0], [ripple_b, 2.2]]:
		var a: AnimatedSprite2D = pair[0]
		var cyc := fmod(t + pair[1], 4.5)
		if cyc < 1.2:
			a.visible = true
			a.frame = int(cyc / 1.2 * 6.0)
			a.modulate = Color(1, 1, 1, 0.95 * (1.0 - cyc / 1.5))
		else:
			a.visible = false
	# lingchao pulse every 12s (last 1.5s)
	var lc := fmod(t, 12.0)
	if lc > 10.5:
		lingchao.visible = true
		lingchao.frame = int((lc - 10.5) / 1.5 * 6.0)
		lingchao.modulate = Color(1, 1, 1, 1.0 * (1.0 - (lc - 10.5) / 1.7))
	else:
		lingchao.visible = false
	# claim sparkle loops every 2.6s
	var sc := fmod(t, 2.6)
	if sc < 0.9:
		sparkle_claim.visible = true
		sparkle_claim.frame = int(sc / 0.9 * 6.0)
		sparkle_claim.modulate = Color(1, 1, 1, 0.7 * (1.0 - sc / 1.0))
	else:
		sparkle_claim.visible = false
	# gentle claim bob
	if claim_group != null:
		claim_group.position.y = claim_home_y + sin(t * 1.3) * 2.0
	# glows breathing
	for g in glows:
		var s: Sprite2D = g["s"]
		var a: float = g["base"] * (0.86 + 0.14 * sin(t * 1.1 + float(g["phase"])))
		if s.position.distance_to(Vector2(540, 1360)) < 1.0:
			a = g["base"] * (0.8 + 0.25 * max(0.0, sin(t * 0.9)) + 0.08 * sin(t * 4.0))
		s.modulate = Color(1, 1, 1, a)
	# motes
	if motes != null:
		motes.t = t
		motes.queue_redraw()
	# ui dots
	if hud != null and hud.has_method("set_time"):
		hud.set_time(t)
