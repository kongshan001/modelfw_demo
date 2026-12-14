extends Node3D

# Builds and drives the 17 pooled effect rigs (all original procedural geometry,
# shaders and GPU-animated MultiMesh particle fields). Every rig is constructed
# once in _ready(); triggering only resets its clock and shows it, so the
# GL Compatibility pipeline is never rebuilt while playing.

const L := preload("res://scripts/fx_mesh_lib.gd")
const C := preload("res://scripts/fx_catalog.gd")

var rigs: Array[FxRig] = []
var params: Dictionary = {}
var current: int = -1


func _ready() -> void:
	params = C.default_params()
	_build_all()


func _build_all() -> void:
	_build_holy_pillars()
	_build_fire_domes()
	_build_void_beams()
	_build_red_pillars()
	_build_crescent_arcs()
	_build_star_fall()
	_build_fire_ice()
	_build_tide_swirl()
	_build_star_quake()
	_build_thunder_dual()
	_build_element_arrows()
	_build_eclipse_missile()
	_build_gold_five()
	_build_gold_abc()
	_build_five_shields()
	_build_molten_body()
	_build_burn_quake()


func _new_rig(idx: int) -> FxRig:
	var info: Dictionary = C.EFFECTS[idx]
	var r := FxRig.new()
	r.name = "Rig_" + str(info["id"])
	r.effect_id = str(info["id"])
	r.base_dur = float(info["dur"])
	r.visible = false
	add_child(r)
	rigs.append(r)
	return r


func _pfield(r: FxRig, count: int, p: Dictionary, seed_val: int, color: Color, pos: Vector3 = Vector3.ZERO) -> MultiMeshInstance3D:
	var mmi := L.particle_field(count, p, seed_val)
	var m := mmi.material_override as ShaderMaterial
	m.set_shader_parameter("u_color", color)
	r.reg(m, "u_color", color)
	r.reg_pf_size(m, float(p.get("u_size", 1.0)))
	mmi.position = pos
	r.add_child(mmi)
	return mmi


func _pfield_mat(mmi: MultiMeshInstance3D) -> ShaderMaterial:
	return mmi.material_override as ShaderMaterial


func _orient_beam(mi: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var d := to - from
	var dist := d.length()
	var dir := d / maxf(dist, 0.001)
	var q := Quaternion(Vector3.UP, dir)
	mi.transform = Transform3D(Basis(q), (from + to) * 0.5)
	mi.scale = Vector3(1.0, dist, 1.0)


# --- stage API -------------------------------------------------------------

func prepare(idx: int) -> void:
	if idx < 0 or idx >= rigs.size():
		return
	var r := rigs[idx]
	r.duration_scale = float(params.get("life", 1.0))
	r.params = params
	r.speed_scale = float(params.get("speed", 1.0))


func select_rig(idx: int) -> void:
	for i in rigs.size():
		if i != idx and rigs[i].active:
			rigs[i].stop()
	current = idx
	prepare(idx)


func trigger(idx: int) -> void:
	if idx < 0 or idx >= rigs.size():
		return
	prepare(idx)
	rigs[idx].trigger()


func stop_all() -> void:
	for r in rigs:
		if r.active or r.visible:
			r.stop()


func stop_current() -> void:
	if current >= 0 and current < rigs.size():
		rigs[current].stop()


func advance(dt: float) -> void:
	var speed: float = float(params.get("speed", 1.0))
	var life: float = float(params.get("life", 1.0))
	for r in rigs:
		if r.active:
			r.advance(dt, speed, life, params)


func set_params(p: Dictionary) -> void:
	params = p
	for r in rigs:
		r.params = p
		r.duration_scale = float(p.get("life", 1.0))
		r.speed_scale = float(p.get("speed", 1.0))
	if current >= 0 and current < rigs.size():
		rigs[current]._apply()


func current_rig() -> FxRig:
	if current >= 0 and current < rigs.size():
		return rigs[current]
	return null


func is_active() -> bool:
	var r := current_rig()
	return r != null and r.active


func current_progress() -> float:
	var r := current_rig()
	return r.progress() if r != null else 0.0


func active_count() -> int:
	var n := 0
	for r in rigs:
		if r.active:
			n += 1
	return n


func snapshot_all() -> Array:
	var out: Array = []
	for r in rigs:
		out.append(r.snapshot())
	return out


func total_materials() -> int:
	var n := 0
	for r in rigs:
		n += r.mats.size()
	return n


# --- E01 圣裁·六曜天柱 --------------------------------------------------------

func _build_holy_pillars() -> void:
	var r := _new_rig(0)
	var gold := Color(1.0, 0.72, 0.24)
	var core := Color(1.0, 0.93, 0.70)
	var bases := [
		Vector3(-3.3, 0.0, -0.4), Vector3(-1.9, 0.0, -1.9), Vector3(1.2, 0.0, -2.1),
		Vector3(3.2, 0.0, -0.2), Vector3(-2.6, 0.0, 1.3), Vector3(2.6, 0.0, 1.2),
	]
	var pm: Array = []
	var fx: Array = []
	var rune_mats: Array = []
	var pillar_nodes: Array = []
	for i in bases.size():
		var b: Vector3 = bases[i]
		var shell := L.cylinder(0.32, 8.0, L.SH_PILLAR, {"u_mode": 0, "u_color": gold, "u_core_color": core, "u_width": 0.64}, 0.80, 18)
		shell.position = b + Vector3(0, 4.0, 0)
		var sm := shell.material_override as ShaderMaterial
		r.reg(sm, "u_color", gold)
		r.reg(sm, "u_core_color", core)
		r.add_child(shell)
		pillar_nodes.append(shell)
		pm.append(sm)
		var hot := L.cylinder(0.07, 8.0, L.SH_PILLAR, {"u_mode": 3, "u_color": core, "u_core_color": core, "u_width": 0.14}, 0.85, 10)
		hot.position = b + Vector3(0, 4.0, 0)
		var hm := hot.material_override as ShaderMaterial
		r.reg(hm, "u_color", core)
		r.reg(hm, "u_core_color", core)
		r.add_child(hot)
		pm.append(hm)
		var rune := L.flat(2.4, L.SH_RUNE, {"u_style": 0, "u_color": gold, "u_color2": Color(1.0, 0.92, 0.66), "u_seed": float(i)}, 0.035)
		rune.position = b + Vector3(0, 0.035, 0)
		r.reg_mi(rune)
		r.reg_size(rune, Vector3(2.4, 2.4, 2.4))
		r.add_child(rune)
		rune_mats.append(rune.material_override)
		var glow := L.billboard(1.25, L.SH_ORB, {"u_mode": 0, "u_color": gold, "u_core": core})
		glow.position = b + Vector3(0, 0.5, 0)
		r.reg_mi(glow, "u_color", gold)
		r.reg_mi(glow, "u_core", core)
		r.reg_size(glow, Vector3(1.25, 1.25, 1.25))
		r.add_child(glow)
		fx.append(glow.material_override)
		var star := L.billboard(1.5, L.SH_ORB, {"u_mode": 3, "u_color": gold, "u_core": core})
		star.position = b + Vector3(0, 0.3, 0)
		r.reg_mi(star, "u_color", gold)
		r.reg_mi(star, "u_core", core)
		r.reg_size(star, Vector3(1.5, 1.5, 1.5))
		r.add_child(star)
		fx.append(star.material_override)
	_pfield(r, 120, {"u_shape": 1, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 3.4, "u_spread": 2.6, "u_size": 0.16, "u_gravity": 0.25, "u_aspect": 1.0}, 101, Color(1.0, 0.84, 0.48))
	_pfield(r, 80, {"u_shape": 0, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 3.6, "u_spread": 2.2, "u_size": 0.10}, 102, Color(1.0, 0.92, 0.66))
	r.data = {"pillar_mats": pm, "fx_mats": fx, "rune_mats": rune_mats, "pillar_nodes": pillar_nodes}
	r.on_update = _upd_holy.bind(r)


func _upd_holy(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var pm: Array = r.data["pillar_mats"]
	var fx: Array = r.data["fx_mats"]
	var rune_mats: Array = r.data["rune_mats"]
	var pillar_nodes: Array = r.data["pillar_nodes"]
	var n := 6
	for i in n:
		var lt := clampf((prog - float(i) * 0.05) / 0.74, 0.0, 1.0)
		func_set(pm[i * 2], "u_local_t", lt)
		func_set(pm[i * 2 + 1], "u_local_t", lt)
		func_set(fx[i * 2], "u_t", lt)
		func_set(fx[i * 2 + 1], "u_t", lt)
		(rune_mats[i] as ShaderMaterial).set_shader_parameter("u_t", lt)
		var node := pillar_nodes[i] as Node3D
		node.scale = Vector3(size, 1.0, size)


func func_set(m: ShaderMaterial, key: String, value: Variant) -> void:
	m.set_shader_parameter(key, value)


# --- E02 炎爆·连珠火穹 --------------------------------------------------------

func _build_fire_domes() -> void:
	var r := _new_rig(1)
	var c1 := Color(1.0, 0.40, 0.07)
	var c2 := Color(1.0, 0.78, 0.26)
	var dark := Color(0.12, 0.03, 0.01)
	var defs := [
		Vector3(-2.5, 0.0, -0.3), Vector3(1.4, 0.0, -1.7), Vector3(3.1, 0.0, 0.2), Vector3(0.1, 0.0, 1.7),
	]
	var radii := [1.0, 1.05, 1.35, 0.85]
	var domes: Array = []
	var dome_nodes: Array = []
	var halos: Array = []
	var halo_nodes: Array = []
	var halo_bases: Array = []
	var rune_mats: Array = []
	for i in defs.size():
		var rad: float = radii[i]
		var d := L.sphere(rad, L.SH_LAVA, {"u_mode": 0, "u_color": c1, "u_color2": c2, "u_dark": dark, "u_seed": float(i) * 1.7})
		d.position = (defs[i] as Vector3) + Vector3(0, rad * 0.55, 0)
		var dm := d.material_override as ShaderMaterial
		r.reg(dm, "u_color", c1)
		r.reg(dm, "u_color2", c2)
		r.add_child(d)
		domes.append(dm)
		dome_nodes.append(d)
		var halo := L.billboard(rad * 3.6, L.SH_ORB, {"u_mode": 4, "u_color": c1, "u_core": c2})
		halo.position = d.position + Vector3(0, 0.1, 0)
		r.reg_mi(halo, "u_color", c1)
		r.reg_mi(halo, "u_core", c2)
		r.reg_size(halo, Vector3(rad * 3.6, rad * 3.6, rad * 3.6))
		r.add_child(halo)
		halos.append(halo.material_override)
		halo_nodes.append(halo)
		halo_bases.append(Vector3(rad * 3.6, rad * 3.6, rad * 3.6))
		var ring := L.flat(rad * 2.9, L.SH_RUNE, {"u_style": 1, "u_color": c1, "u_color2": c2, "u_seed": float(i)}, 0.04)
		ring.position = (defs[i] as Vector3) + Vector3(0, 0.04, 0)
		r.reg_mi(ring)
		r.reg_size(ring, Vector3(rad * 2.9, rad * 2.9, rad * 2.9))
		r.add_child(ring)
		rune_mats.append(ring.material_override)
	_pfield(r, 120, {"u_shape": 3, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 3.2, "u_spread": 2.4, "u_size": 0.30, "u_gravity": 0.15, "u_aspect": 1.8}, 201, Color(1.0, 0.58, 0.16))
	_pfield(r, 80, {"u_shape": 2, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 1.6, "u_spread": 2.6, "u_size": 0.26, "u_gravity": 0.6, "u_aspect": 2.0}, 202, Color(1.0, 0.78, 0.36))
	_pfield(r, 120, {"u_shape": 1, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 3.4, "u_spread": 2.4, "u_size": 0.12, "u_gravity": 0.1}, 203, Color(1.0, 0.64, 0.24))
	r.data = {
		"domes": domes, "dome_nodes": dome_nodes, "halos": halos, "halo_nodes": halo_nodes,
		"halo_bases": halo_bases, "rune_mats": rune_mats,
	}
	r.on_update = _upd_fire_domes.bind(r)


func _upd_fire_domes(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var domes: Array = r.data["domes"]
	var dome_nodes: Array = r.data["dome_nodes"]
	var halos: Array = r.data["halos"]
	var halo_nodes: Array = r.data["halo_nodes"]
	var halo_bases: Array = r.data["halo_bases"]
	var rune_mats: Array = r.data["rune_mats"]
	for i in domes.size():
		var lt := clampf((prog - float(i) * 0.06) / 0.74, 0.0, 1.0)
		var pop := sin(clampf(lt / 0.16, 0.0, 1.0) * PI * 0.5)
		var out := 1.0 - smoothstep(0.80, 1.0, lt)
		var s := maxf(0.001, pop * out) * size
		(dome_nodes[i] as Node3D).scale = Vector3(s, s, s)
		func_set(domes[i] as ShaderMaterial, "u_time", float(r.elapsed) + float(i) * 0.7)
		(halo_nodes[i] as Node3D).scale = (halo_bases[i] as Vector3) * size
		func_set(halos[i] as ShaderMaterial, "u_t", clampf(lt, 0.0, 1.0))
		func_set(rune_mats[i] as ShaderMaterial, "u_t", clampf((prog - 0.12) / 0.80, 0.0, 1.0))


# --- E03 虚蚀·六门贯光 --------------------------------------------------------

func _build_void_beams() -> void:
	var r := _new_rig(2)
	var purple := Color(0.58, 0.28, 1.0)
	var core := Color(0.92, 0.84, 1.0)
	var angles_deg := [168.0, 144.0, 118.0, 62.0, 36.0, 12.0]
	var orb_nodes: Array = []
	var beam_nodes: Array = []
	var orb_mats: Array = []
	var beam_mats: Array = []
	var crack_mats: Array = []
	var impact_nodes: Array = []
	var impact_mats: Array = []
	for i in 6:
		var a := deg_to_rad(float(angles_deg[i]))
		var orb_pos := Vector3(cos(a) * 4.0, 3.1 + 0.22 * float(i % 3), -sin(a) * 2.2 - 0.4)
		var target := Vector3(orb_pos.x * 0.55, 0.0, orb_pos.z * 0.45 + 0.5)
		var orb := L.billboard(1.7, L.SH_ORB, {"u_mode": 1, "u_color": purple, "u_core": core, "u_inner": 0.62, "u_seed": float(i) * 0.9})
		orb.position = orb_pos
		r.reg_mi(orb, "u_color", purple)
		r.reg_mi(orb, "u_core", core)
		orb.scale = Vector3(1.7, 1.7, 1.0)
		r.add_child(orb)
		orb_nodes.append(orb)
		orb_mats.append(orb.material_override)
		var beam := L.cylinder(0.085, 1.0, L.SH_PILLAR, {"u_mode": 1, "u_color": purple, "u_core_color": core, "u_height": 1.0}, 1.0, 10)
		_orient_beam(beam, orb_pos, target)
		var bm := beam.material_override as ShaderMaterial
		r.reg(bm, "u_color", purple)
		r.reg(bm, "u_core_color", core)
		r.add_child(beam)
		beam_nodes.append(beam)
		beam_mats.append(bm)
		var outer := L.cylinder(0.20, 1.0, L.SH_PILLAR, {"u_mode": 4, "u_color": purple, "u_core_color": core, "u_height": 1.0}, 1.0, 10)
		_orient_beam(outer, orb_pos, target)
		var om := outer.material_override as ShaderMaterial
		r.reg(om, "u_color", purple)
		r.reg(om, "u_core_color", core)
		r.add_child(outer)
		beam_mats.append(om)
		var crack := L.flat(2.3, L.SH_RUNE, {"u_style": 2, "u_color": purple, "u_color2": core, "u_seed": float(i)}, 0.04)
		crack.position = target + Vector3(0, 0.045, 0)
		r.reg_mi(crack, "u_color", purple)
		r.reg_mi(crack, "u_color2", core)
		r.add_child(crack)
		crack_mats.append(crack.material_override)
		var imp := L.billboard(1.4, L.SH_ORB, {"u_mode": 0, "u_color": purple, "u_core": core})
		imp.position = target + Vector3(0, 0.25, 0)
		r.reg_mi(imp, "u_color", purple)
		r.reg_mi(imp, "u_core", core)
		r.add_child(imp)
		impact_nodes.append(imp)
		impact_mats.append(imp.material_override)
	_pfield(r, 120, {"u_shape": 2, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.8, "u_spread": 2.4, "u_size": 0.24, "u_gravity": 0.5, "u_aspect": 1.9}, 301, Color(0.70, 0.42, 1.0))
	_pfield(r, 100, {"u_shape": 0, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 3.2, "u_spread": 2.0, "u_size": 0.10}, 302, Color(0.84, 0.62, 1.0))
	r.data = {
		"orb_nodes": orb_nodes, "beam_nodes": beam_nodes, "orb_mats": orb_mats,
		"beam_mats": beam_mats, "crack_mats": crack_mats, "impact_nodes": impact_nodes,
		"impact_mats": impact_mats,
	}
	r.on_update = _upd_void_beams.bind(r)


func _upd_void_beams(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var orb_nodes: Array = r.data["orb_nodes"]
	var orb_mats: Array = r.data["orb_mats"]
	var beam_mats: Array = r.data["beam_mats"]
	var crack_mats: Array = r.data["crack_mats"]
	var impact_nodes: Array = r.data["impact_nodes"]
	var impact_mats: Array = r.data["impact_mats"]
	for i in 6:
		var ot := clampf((prog - float(i) * 0.02) / 0.16, 0.0, 1.0)
		var bt := clampf((prog - 0.12 - float(i) * 0.035) / 0.62, 0.0, 1.0)
		var orb := orb_nodes[i] as Node3D
		var pop := sin(clampf(ot, 0.0, 1.0) * PI * 0.5) * (1.0 + 0.10 * sin(float(r.elapsed) * 8.0 + float(i)))
		orb.scale = Vector3(1.7, 1.7, 1.0) * pop * size
		func_set(orb_mats[i] as ShaderMaterial, "u_t", prog)
		func_set(beam_mats[i * 2] as ShaderMaterial, "u_local_t", bt)
		func_set(beam_mats[i * 2 + 1] as ShaderMaterial, "u_local_t", bt)
		(beam_mats[i * 2] as ShaderMaterial).set_shader_parameter("u_alpha", 1.0)
		func_set(crack_mats[i] as ShaderMaterial, "u_t", clampf((prog - 0.18 - float(i) * 0.035) / 0.74, 0.0, 1.0))
		var imp := impact_nodes[i] as Node3D
		imp.scale = Vector3(1.4, 1.4, 1.0) * (0.5 + 0.5 * sin(clampf(bt / 0.2, 0.0, 1.0) * PI * 0.5)) * size
		func_set(impact_mats[i] as ShaderMaterial, "u_t", bt)


# --- E04 赤裁·绯红天柱 --------------------------------------------------------

func _build_red_pillars() -> void:
	var r := _new_rig(3)
	var red := Color(1.0, 0.10, 0.08)
	var core := Color(1.0, 0.82, 0.74)
	var bases := [
		Vector3(-3.3, 0.0, -0.4), Vector3(-1.6, 0.0, -2.0), Vector3(1.0, 0.0, -2.2),
		Vector3(3.3, 0.0, -0.3), Vector3(1.2, 0.0, 1.5),
	]
	var pm: Array = []
	var fx: Array = []
	var rune_mats: Array = []
	var pillar_nodes: Array = []
	for i in bases.size():
		var b: Vector3 = bases[i]
		var shell := L.cylinder(0.30, 8.0, L.SH_PILLAR, {"u_mode": 2, "u_color": red, "u_core_color": core, "u_width": 0.6}, 0.80, 16)
		shell.position = b + Vector3(0, 4.0, 0)
		var sm := shell.material_override as ShaderMaterial
		r.reg(sm, "u_color", red)
		r.reg(sm, "u_core_color", core)
		r.add_child(shell)
		pillar_nodes.append(shell)
		pm.append(sm)
		var hot := L.cylinder(0.06, 8.0, L.SH_PILLAR, {"u_mode": 3, "u_color": core, "u_core_color": core, "u_width": 0.12}, 0.85, 10)
		hot.position = b + Vector3(0, 4.0, 0)
		var hm := hot.material_override as ShaderMaterial
		r.reg(hm, "u_color", core)
		r.reg(hm, "u_core_color", core)
		r.add_child(hot)
		pm.append(hm)
		var rune := L.flat(2.8, L.SH_RUNE, {"u_style": 3, "u_color": red, "u_color2": Color(1.0, 0.66, 0.58), "u_seed": float(i)}, 0.035)
		rune.position = b + Vector3(0, 0.035, 0)
		r.reg_mi(rune)
		r.reg_size(rune, Vector3(2.8, 2.8, 2.8))
		r.add_child(rune)
		rune_mats.append(rune.material_override)
		var glow := L.billboard(1.3, L.SH_ORB, {"u_mode": 0, "u_color": red, "u_core": core})
		glow.position = b + Vector3(0, 0.45, 0)
		r.reg_mi(glow, "u_color", red)
		r.reg_mi(glow, "u_core", core)
		r.reg_size(glow, Vector3(1.3, 1.3, 1.3))
		r.add_child(glow)
		fx.append(glow.material_override)
		var star := L.billboard(1.9, L.SH_ORB, {"u_mode": 3, "u_color": red, "u_core": core})
		star.position = b + Vector3(0, 0.35, 0)
		r.reg_mi(star, "u_color", red)
		r.reg_mi(star, "u_core", core)
		r.reg_size(star, Vector3(1.9, 1.9, 1.9))
		r.add_child(star)
		fx.append(star.material_override)
	_pfield(r, 100, {"u_shape": 1, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 3.2, "u_spread": 2.4, "u_size": 0.14, "u_gravity": 0.2}, 401, Color(1.0, 0.42, 0.36))
	_pfield(r, 100, {"u_shape": 3, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 1.4, "u_spread": 2.4, "u_size": 0.26, "u_gravity": 0.5, "u_aspect": 1.8}, 402, Color(1.0, 0.28, 0.22))
	r.data = {"pillar_mats": pm, "fx_mats": fx, "rune_mats": rune_mats, "pillar_nodes": pillar_nodes}
	r.on_update = _upd_red_pillars.bind(r)


func _upd_red_pillars(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var pm: Array = r.data["pillar_mats"]
	var fx: Array = r.data["fx_mats"]
	var rune_mats: Array = r.data["rune_mats"]
	var pillar_nodes: Array = r.data["pillar_nodes"]
	for i in 5:
		var lt := clampf((prog - float(i) * 0.05) / 0.74, 0.0, 1.0)
		func_set(pm[i * 2] as ShaderMaterial, "u_local_t", lt)
		func_set(pm[i * 2 + 1] as ShaderMaterial, "u_local_t", lt)
		func_set(fx[i * 2] as ShaderMaterial, "u_t", lt)
		func_set(fx[i * 2 + 1] as ShaderMaterial, "u_t", lt)
		(rune_mats[i] as ShaderMaterial).set_shader_parameter("u_t", lt)
		(pillar_nodes[i] as Node3D).scale = Vector3(size, 1.0, size)


# --- E05 弧焰·十二式同屏 ------------------------------------------------------

func _build_crescent_arcs() -> void:
	var r := _new_rig(4)
	var cols := [
		Color(1.0, 0.36, 0.62), Color(1.0, 0.60, 0.24), Color(1.0, 0.82, 0.25), Color(0.55, 1.0, 0.23),
		Color(0.24, 0.96, 0.78), Color(0.21, 0.78, 1.0), Color(0.37, 0.48, 1.0), Color(0.64, 0.36, 1.0),
		Color(1.0, 0.36, 0.88), Color(1.0, 0.28, 0.28), Color(1.0, 0.70, 0.28), Color(0.49, 1.0, 0.60),
	]
	var layout := [
		[-3.2, 4.0, 0.85, 2.45], [-1.3, 4.3, -0.45, 2.35], [0.7, 4.1, 0.5, 2.25], [2.6, 3.9, -0.55, 2.40],
		[-4.1, 2.8, -0.3, 2.30], [-2.2, 2.9, 0.45, 2.45], [0.0, 2.8, -0.65, 2.30], [2.1, 2.9, 0.35, 2.35], [4.0, 2.7, -0.4, 2.25],
		[-2.7, 1.45, 0.3, 2.15], [1.2, 1.35, -0.2, 2.20], [3.4, 1.55, 0.25, 2.15],
	]
	var mats: Array = []
	var nodes: Array = []
	var sizes: Array = []
	for i in layout.size():
		var it: Array = layout[i]
		var c: Color = cols[i]
		var core := c.lerp(Color.WHITE, 0.62)
		var mi := L.billboard(float(it[3]), L.SH_CRESCENT, {"u_color": c, "u_core": core, "u_seed": float(i) * 0.37, "u_rot": float(it[2])})
		mi.position = Vector3(float(it[0]), float(it[1]), 0.0)
		r.reg_mi(mi, "u_color", c)
		r.reg_mi(mi, "u_core", core)
		r.add_child(mi)
		mats.append(mi.material_override)
		nodes.append(mi)
		sizes.append(float(it[3]))
	_pfield(r, 80, {"u_shape": 1, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 4.2, "u_spread": 2.4, "u_size": 0.09}, 501, Color(1.0, 0.93, 0.82))
	r.data = {"mats": mats, "nodes": nodes, "sizes": sizes}
	r.on_update = _upd_crescent.bind(r)


func _upd_crescent(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var mats: Array = r.data["mats"]
	var nodes: Array = r.data["nodes"]
	var sizes: Array = r.data["sizes"]
	for i in mats.size():
		var lt := clampf((prog - float(i) * 0.028) / 0.72, 0.0, 1.0)
		func_set(mats[i] as ShaderMaterial, "u_local_t", lt)
		var pop := 1.0 + 0.12 * sin(clampf(lt * 2.2, 0.0, 1.0) * PI)
		var sc: float = float(sizes[i]) * size * pop
		(nodes[i] as Node3D).scale = Vector3(sc, sc, 1.0)


# --- E06 星坠·七色同屏 --------------------------------------------------------

func _build_star_fall() -> void:
	var r := _new_rig(5)
	var cols := [
		Color(1.0, 1.0, 1.0), Color(0.45, 0.90, 1.0), Color(0.36, 0.52, 1.0),
		Color(0.55, 1.0, 0.45), Color(1.0, 0.86, 0.32), Color(1.0, 0.56, 0.24),
		Color(1.0, 0.40, 0.88),
	]
	var spots := [
		Vector3(-4.1, 0.0, -0.9), Vector3(-2.5, 0.0, 0.7), Vector3(-0.9, 0.0, -1.3),
		Vector3(0.7, 0.0, 0.6), Vector3(2.1, 0.0, -1.1), Vector3(3.4, 0.0, 0.8), Vector3(4.5, 0.0, -0.3),
	]
	var star_nodes: Array = []
	var star_mats: Array = []
	var ring_mats: Array = []
	var pillar_mats: Array = []
	var flash_nodes: Array = []
	var flash_mats: Array = []
	var pfield_mats: Array = []
	for i in spots.size():
		var c: Color = cols[i]
		var pos: Vector3 = spots[i]
		var core := c.lerp(Color.WHITE, 0.7)
		var star := L.billboard(1.0, L.SH_METEOR, {"u_color": c, "u_core": core, "u_seed": float(i) * 1.3, "u_trail": 0.8})
		star.scale = Vector3(0.85, 3.0, 1.0)
		star.position = pos + Vector3(0, 5.0, 0)
		r.reg_mi(star, "u_color", c)
		r.reg_mi(star, "u_core", core)
		r.add_child(star)
		star_nodes.append(star)
		star_mats.append(star.material_override)
		var ring := L.flat(2.4, L.SH_RUNE, {"u_style": 1, "u_color": c, "u_color2": core, "u_seed": float(i) * 0.7}, 0.04)
		ring.position = pos + Vector3(0, 0.04, 0)
		r.reg_mi(ring, "u_color", c)
		r.reg_mi(ring, "u_color2", core)
		r.reg_size(ring, Vector3(2.4, 2.4, 2.4))
		r.add_child(ring)
		ring_mats.append(ring.material_override)
		var pil := L.cylinder(0.10, 2.4, L.SH_PILLAR, {"u_mode": 1, "u_color": c, "u_core_color": core, "u_height": 2.4}, 1.0, 10)
		pil.position = pos + Vector3(0, 1.2, 0)
		var pim := pil.material_override as ShaderMaterial
		r.reg(pim, "u_color", c)
		r.reg(pim, "u_core_color", core)
		r.add_child(pil)
		pillar_mats.append(pim)
		var flash := L.billboard(1.8, L.SH_ORB, {"u_mode": 3, "u_color": c, "u_core": core})
		flash.position = pos + Vector3(0, 0.35, 0)
		r.reg_mi(flash, "u_color", c)
		r.reg_mi(flash, "u_core", core)
		r.add_child(flash)
		flash_nodes.append(flash)
		flash_mats.append(flash.material_override)
		var pf := _pfield(r, 32, {"u_shape": 1, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.2, "u_spread": 1.5, "u_size": 0.14, "u_gravity": 0.5}, 600 + i, c, pos)
		pfield_mats.append(_pfield_mat(pf))
	_pfield(r, 100, {"u_shape": 0, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 4.5, "u_spread": 2.0, "u_size": 0.09}, 650, Color(1.0, 0.96, 0.88))
	r.data = {
		"star_nodes": star_nodes, "star_mats": star_mats, "ring_mats": ring_mats,
		"pillar_mats": pillar_mats, "flash_nodes": flash_nodes, "flash_mats": flash_mats,
		"pfield_mats": pfield_mats, "spots": spots, "sizes_ring": [2.4],
	}
	r.on_update = _upd_star_fall.bind(r)


func _upd_star_fall(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var star_nodes: Array = r.data["star_nodes"]
	var star_mats: Array = r.data["star_mats"]
	var ring_mats: Array = r.data["ring_mats"]
	var pillar_mats: Array = r.data["pillar_mats"]
	var flash_nodes: Array = r.data["flash_nodes"]
	var flash_mats: Array = r.data["flash_mats"]
	var pfield_mats: Array = r.data["pfield_mats"]
	var spots: Array = r.data["spots"]
	for i in star_nodes.size():
		var start := float(i) * 0.015
		var land_t := 0.30
		var ft := clampf((prog - start) / land_t, 0.0, 1.0)
		var land_at := start + land_t
		var star := star_nodes[i] as Node3D
		if prog <= land_at:
			var e := ft * ft
			var base_pos: Vector3 = spots[i]
			star.position = Vector3(base_pos.x, lerpf(5.2, 0.25, e), base_pos.z)
			star.scale = Vector3(0.85, 3.0, 1.0) * size
			star.visible = true
			func_set(star_mats[i] as ShaderMaterial, "u_t", 0.12)
		else:
			star.visible = false
		var lt := clampf((prog - land_at + 0.02) / 0.62, 0.0, 1.0)
		func_set(ring_mats[i] as ShaderMaterial, "u_t", lt)
		func_set(pillar_mats[i] as ShaderMaterial, "u_local_t", lt)
		var flash := flash_nodes[i] as Node3D
		flash.scale = Vector3(1.8, 1.8, 1.0) * size * (0.4 + 0.6 * sin(clampf(lt / 0.18, 0.0, 1.0) * PI * 0.5))
		func_set(flash_mats[i] as ShaderMaterial, "u_t", lt)
		func_set(pfield_mats[i] as ShaderMaterial, "u_t", lt)


# --- E07 冰火双陨·双系同屏 ----------------------------------------------------

func _build_fire_ice() -> void:
	var r := _new_rig(6)
	var fire := Color(1.0, 0.45, 0.10)
	var fire_core := Color(1.0, 0.86, 0.52)
	var ice := Color(0.42, 0.78, 1.0)
	var ice_core := Color(0.92, 0.98, 1.0)
	var sides := [
		{"x": -1.9, "col": fire, "core": fire_core},
		{"x": 1.9, "col": ice, "core": ice_core},
	]
	var meteors: Array = []
	var meteor_mats: Array = []
	var effects: Array = []   # per side arrays of [mat...]
	for i in 2:
		var s: Dictionary = sides[i]
		var c: Color = s["col"]
		var cc: Color = s["core"]
		var x: float = s["x"]
		var m := L.billboard(1.0, L.SH_METEOR, {"u_color": c, "u_core": cc, "u_seed": float(i) * 2.1, "u_trail": 0.7})
		m.scale = Vector3(0.8, 2.8, 1.0)
		m.position = Vector3(x * 1.8, 5.0, -1.0)
		r.reg_mi(m, "u_color", c)
		r.reg_mi(m, "u_core", cc)
		r.add_child(m)
		meteors.append(m)
		meteor_mats.append(m.material_override)
		var mats_i: Array = []
		var ring := L.flat(2.8, L.SH_RUNE, {"u_style": 1, "u_color": c, "u_color2": cc, "u_seed": float(i)}, 0.04)
		ring.position = Vector3(x, 0.04, 0)
		r.reg_mi(ring, "u_color", c)
		r.reg_mi(ring, "u_color2", cc)
		r.reg_size(ring, Vector3(2.8, 2.8, 2.8))
		r.add_child(ring)
		mats_i.append(ring.material_override)
		var star := L.billboard(2.2, L.SH_ORB, {"u_mode": 3, "u_color": c, "u_core": cc})
		star.position = Vector3(x, 0.7, 0)
		r.reg_mi(star, "u_color", c)
		r.reg_mi(star, "u_core", cc)
		r.reg_size(star, Vector3(2.2, 2.2, 2.2))
		r.add_child(star)
		mats_i.append(star.material_override)
		var glow := L.billboard(2.6, L.SH_ORB, {"u_mode": 0, "u_color": c, "u_core": cc})
		glow.position = Vector3(x, 0.45, 0)
		r.reg_mi(glow, "u_color", c)
		r.reg_mi(glow, "u_core", cc)
		r.reg_size(glow, Vector3(2.6, 2.6, 2.6))
		r.add_child(glow)
		mats_i.append(glow.material_override)
		effects.append(mats_i)
	# fire side: flames + feather burst
	var f1 := L.billboard(1.0, L.SH_VORTEX, {"u_mode": 1, "u_color": fire, "u_core": fire_core, "u_seed": 0.7})
	f1.scale = Vector3(1.3, 2.0, 1.0)
	f1.position = Vector3(-1.9, 1.1, 0.1)
	r.reg_mi(f1, "u_color", fire)
	r.reg_mi(f1, "u_core", fire_core)
	r.add_child(f1)
	(effects[0] as Array).append(f1.material_override)
	var f2 := L.billboard(1.0, L.SH_VORTEX, {"u_mode": 1, "u_color": fire, "u_core": fire_core, "u_seed": 2.3})
	f2.scale = Vector3(0.8, 1.4, 1.0)
	f2.position = Vector3(-2.5, 0.8, 0.0)
	r.reg_mi(f2, "u_color", fire)
	r.reg_mi(f2, "u_core", fire_core)
	r.add_child(f2)
	(effects[0] as Array).append(f2.material_override)
	_pfield(r, 80, {"u_shape": 3, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.4, "u_spread": 1.9, "u_size": 0.44, "u_gravity": 0.55, "u_aspect": 1.5}, 701, Color(1.0, 0.62, 0.22), Vector3(-1.9, 0.35, 0))
	_pfield(r, 80, {"u_shape": 3, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.4, "u_spread": 1.9, "u_size": 0.40, "u_gravity": 0.45, "u_aspect": 1.5}, 702, Color(0.74, 0.92, 1.0), Vector3(1.9, 0.35, 0))
	_pfield(r, 60, {"u_shape": 4, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 1.5, "u_spread": 1.8, "u_size": 0.24}, 703, Color(0.86, 0.96, 1.0), Vector3(1.9, 0.0, 0))
	_pfield(r, 80, {"u_shape": 1, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 1.4, "u_spread": 1.8, "u_size": 0.11, "u_gravity": 0.15}, 704, Color(1.0, 0.72, 0.34), Vector3(-1.9, 0.0, 0))
	r.data = {"meteors": meteors, "meteor_mats": meteor_mats, "effects": effects, "xs": [-1.9, 1.9]}
	r.on_update = _upd_fire_ice.bind(r)


func _upd_fire_ice(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var meteors: Array = r.data["meteors"]
	var meteor_mats: Array = r.data["meteor_mats"]
	var effects: Array = r.data["effects"]
	var xs: Array = r.data["xs"]
	for i in 2:
		var x: float = xs[i]
		var land := 0.28
		var mt := clampf(prog / land, 0.0, 1.0)
		var m := meteors[i] as Node3D
		if prog <= land:
			var e := mt * mt
			m.position = Vector3(lerpf(x * 1.8, x, e), lerpf(5.2, 0.3, e), lerpf(-1.2, 0.0, e))
			m.scale = Vector3(0.8, 2.8, 1.0) * size
			m.visible = true
		else:
			m.visible = false
		func_set(meteor_mats[i] as ShaderMaterial, "u_t", 0.15)
		var lt := clampf((prog - 0.22) / 0.72, 0.0, 1.0)
		var mats_i: Array = effects[i]
		for k in mats_i.size():
			var mat := mats_i[k] as ShaderMaterial
			if k < 3:
				mat.set_shader_parameter("u_t", lt)
			else:
				mat.set_shader_parameter("u_local_t", lt)
	r.data["_lt"] = clampf((prog - 0.22) / 0.72, 0.0, 1.0)


# --- E08 潮堇双陨·双系同屏 ----------------------------------------------------

func _build_tide_swirl() -> void:
	var r := _new_rig(7)
	var blue := Color(0.20, 0.42, 1.0)
	var blue_core := Color(0.72, 0.92, 1.0)
	var green := Color(0.42, 0.95, 0.14)
	var green_core := Color(0.82, 1.0, 0.55)
	var xs := [-1.9, 1.9]
	var cols := [blue, green]
	var cores := [blue_core, green_core]
	var meteors: Array = []
	var meteor_mats: Array = []
	var swirl_mats: Array = []
	var swirl_nodes: Array = []
	var flash_mats: Array = []
	var splash_mats: Array = []
	for i in 2:
		var c: Color = cols[i]
		var cc: Color = cores[i]
		var x: float = float(xs[i])
		var m := L.billboard(1.0, L.SH_METEOR, {"u_color": c, "u_core": cc, "u_seed": float(i) * 1.9, "u_trail": 0.8})
		m.scale = Vector3(0.8, 2.6, 1.0)
		r.reg_mi(m, "u_color", c)
		r.reg_mi(m, "u_core", cc)
		r.add_child(m)
		meteors.append(m)
		meteor_mats.append(m.material_override)
		var ring := L.flat(3.0, L.SH_RUNE, {"u_style": 4, "u_color": c, "u_color2": cc, "u_seed": float(i)}, 0.045)
		ring.position = Vector3(x, 0.045, 0)
		r.reg_mi(ring, "u_color", c)
		r.reg_mi(ring, "u_color2", cc)
		r.add_child(ring)
		flash_mats.append(ring.material_override)
		var sw := L.flat(3.6, L.SH_SWIRL, {"u_mode": 0 if i == 0 else 1, "u_color": c, "u_color2": cc, "u_seed": float(i) * 1.3}, 0.05)
		sw.position = Vector3(x, 0.05, 0)
		r.reg_mi(sw, "u_color", c)
		r.reg_mi(sw, "u_color2", cc)
		r.reg_size(sw, Vector3(3.6, 3.6, 3.6))
		r.add_child(sw)
		swirl_mats.append(sw.material_override)
		swirl_nodes.append(sw)
		var sp := _pfield(r, 80, {"u_shape": 0, "u_motion": 1, "u_oneshot": 1.0, "u_radius": 0.5, "u_spread": 2.2, "u_size": 0.22, "u_gravity": 0.9}, 800 + i, c, Vector3(x, 0.0, 0))
		splash_mats.append(_pfield_mat(sp))
		_pfield(r, 80, {"u_shape": 5, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 1.5, "u_spread": 1.9, "u_size": 0.26}, 810 + i, cc, Vector3(x, 0.0, 0))
	r.data = {
		"meteors": meteors, "meteor_mats": meteor_mats, "swirl_mats": swirl_mats,
		"swirl_nodes": swirl_nodes, "flash_mats": flash_mats, "splash_mats": splash_mats,
		"xs": xs,
	}
	r.on_update = _upd_tide_swirl.bind(r)


func _upd_tide_swirl(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var meteors: Array = r.data["meteors"]
	var meteor_mats: Array = r.data["meteor_mats"]
	var swirl_mats: Array = r.data["swirl_mats"]
	var swirl_nodes: Array = r.data["swirl_nodes"]
	var flash_mats: Array = r.data["flash_mats"]
	var splash_mats: Array = r.data["splash_mats"]
	var xs: Array = r.data["xs"]
	for i in 2:
		var x: float = float(xs[i])
		var land := 0.24
		var mt := clampf(prog / land, 0.0, 1.0)
		var m := meteors[i] as Node3D
		if prog <= land:
			var e := mt * mt
			m.position = Vector3(lerpf(x * 2.6, x, e), lerpf(5.4, 0.3, e), lerpf(-1.4, 0.0, e))
			m.scale = Vector3(0.8, 2.6, 1.0) * size
			m.visible = true
		else:
			m.visible = false
		func_set(meteor_mats[i] as ShaderMaterial, "u_t", 0.15)
		var lt := clampf((prog - 0.20) / 0.74, 0.0, 1.0)
		var st := clampf((prog - 0.20) / 0.74, 0.0, 1.0)
		func_set(flash_mats[i] as ShaderMaterial, "u_t", st)
		func_set(swirl_mats[i] as ShaderMaterial, "u_t", lt)
		(swirl_nodes[i] as Node3D).scale = Vector3(3.6, 3.6, 3.6) * size
		func_set(splash_mats[i] as ShaderMaterial, "u_t", st)


func _upd_tide_chrono(prog: float, _size: float, _trail: float, _amount: float, r: FxRig) -> void:
	pass


# --- E09 星核震落·双点错时 ----------------------------------------------------

func _build_star_quake() -> void:
	var r := _new_rig(8)
	var orange := Color(1.0, 0.48, 0.20)
	var orange_core := Color(1.0, 0.82, 0.45)
	var blue := Color(0.42, 0.78, 1.0)
	var blue_core := Color(0.84, 0.95, 1.0)
	var sides := [
		{"x": -1.7, "col": orange, "core": orange_core, "dark": Color(0.22, 0.08, 0.03), "start": 0.02, "span": 0.52},
		{"x": 1.7, "col": blue, "core": blue_core, "dark": Color(0.04, 0.10, 0.16), "start": 0.34, "span": 0.56},
	]
	var spheres: Array = []
	var sphere_nodes: Array = []
	var rings: Array = []
	var swirls: Array = []
	var flashes: Array = []
	var pfields: Array = []
	for i in 2:
		var s: Dictionary = sides[i]
		var c: Color = s["col"]
		var cc: Color = s["core"]
		var x: float = float(s["x"])
		var sp := L.sphere(0.85, L.SH_LAVA, {"u_mode": 1, "u_color": c, "u_color2": cc, "u_dark": s["dark"], "u_seed": float(i) * 2.3})
		sp.position = Vector3(x, 0.62, -0.15)
		var spm := sp.material_override as ShaderMaterial
		r.reg(spm, "u_color", c)
		r.reg(spm, "u_color2", cc)
		r.add_child(sp)
		spheres.append(spm)
		sphere_nodes.append(sp)
		var ring := L.flat(3.2, L.SH_RUNE, {"u_style": 4 if i == 1 else 1, "u_color": c, "u_color2": cc, "u_seed": float(i)}, 0.04)
		ring.position = Vector3(x, 0.04, -0.15)
		r.reg_mi(ring, "u_color", c)
		r.reg_mi(ring, "u_color2", cc)
		r.reg_size(ring, Vector3(3.2, 3.2, 3.2))
		r.add_child(ring)
		rings.append(ring.material_override)
		var sw := L.flat(2.6, L.SH_SWIRL, {"u_mode": 2, "u_color": c, "u_color2": cc, "u_seed": float(i) * 1.1}, 0.05)
		sw.position = Vector3(x, 0.05, -0.15)
		r.reg_mi(sw, "u_color", c)
		r.reg_mi(sw, "u_color2", cc)
		r.reg_size(sw, Vector3(2.6, 2.6, 2.6))
		r.add_child(sw)
		swirls.append(sw.material_override)
		var fl := L.billboard(2.0, L.SH_ORB, {"u_mode": 3, "u_color": c, "u_core": cc})
		fl.position = Vector3(x, 0.85, -0.15)
		r.reg_mi(fl, "u_color", c)
		r.reg_mi(fl, "u_core", cc)
		r.add_child(fl)
		flashes.append(fl.material_override)
		var pf := _pfield(r, 80, {"u_shape": 7, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.6, "u_spread": 2.0, "u_size": 0.28, "u_gravity": 0.5}, 900 + i, cc, Vector3(x, 0.4, -0.15))
		pfields.append(_pfield_mat(pf))
	r.data = {
		"spheres": spheres, "sphere_nodes": sphere_nodes, "rings": rings, "swirls": swirls,
		"flashes": flashes, "pfields": pfields, "sides": sides,
	}
	r.on_update = _upd_star_quake.bind(r)


func _upd_star_quake(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var spheres: Array = r.data["spheres"]
	var sphere_nodes: Array = r.data["sphere_nodes"]
	var rings: Array = r.data["rings"]
	var swirls: Array = r.data["swirls"]
	var flashes: Array = r.data["flashes"]
	var pfields: Array = r.data["pfields"]
	var sides: Array = r.data["sides"]
	for i in 2:
		var s: Dictionary = sides[i]
		var lt := clampf((prog - float(s["start"])) / float(s["span"]), 0.0, 1.0)
		var pop := sin(clampf(lt / 0.16, 0.0, 1.0) * PI * 0.5)
		var out := 1.0 - smoothstep(0.72, 1.0, lt)
		var sc := maxf(0.001, pop * out) * size
		(sphere_nodes[i] as Node3D).scale = Vector3(sc, sc, sc)
		func_set(spheres[i] as ShaderMaterial, "u_time", float(r.elapsed) + float(i) * 1.3)
		func_set(rings[i] as ShaderMaterial, "u_t", lt)
		func_set(swirls[i] as ShaderMaterial, "u_t", lt)
		func_set(flashes[i] as ShaderMaterial, "u_t", lt)
		func_set(pfields[i] as ShaderMaterial, "u_t", lt)


# --- E10 雷蚀双陨·双系同屏 ----------------------------------------------------

func _build_thunder_dual() -> void:
	var r := _new_rig(9)
	var gold := Color(1.0, 0.78, 0.24)
	var gold_core := Color(1.0, 0.96, 0.76)
	var purple := Color(0.64, 0.36, 1.0)
	var purple_core := Color(0.94, 0.86, 1.0)
	var xs := [-1.9, 1.9]
	var cols := [gold, purple]
	var cores := [gold_core, purple_core]
	var meteors: Array = []
	var meteor_mats: Array = []
	for i in 2:
		var c: Color = cols[i]
		var cc: Color = cores[i]
		var m := L.billboard(1.0, L.SH_METEOR, {"u_color": c, "u_core": cc, "u_seed": float(i) * 2.7, "u_trail": 0.85, "u_lightning": 1.0})
		m.scale = Vector3(0.9, 3.2, 1.0)
		r.reg_mi(m, "u_color", c)
		r.reg_mi(m, "u_core", cc)
		r.add_child(m)
		meteors.append(m)
		meteor_mats.append(m.material_override)
	# gold side: radial rune disc + shards
	var disc := L.flat(3.4, L.SH_RUNE, {"u_style": 5, "u_color": gold, "u_color2": gold_core, "u_seed": 0.3}, 0.04)
	disc.position = Vector3(-1.9, 0.04, 0)
	r.reg_mi(disc, "u_color", gold)
	r.reg_mi(disc, "u_color2", gold_core)
	r.reg_size(disc, Vector3(3.4, 3.4, 3.4))
	r.add_child(disc)
	var disc_mat := disc.material_override
	var gflash := L.billboard(2.0, L.SH_ORB, {"u_mode": 3, "u_color": gold, "u_core": gold_core})
	gflash.position = Vector3(-1.9, 0.7, 0)
	r.reg_mi(gflash, "u_color", gold)
	r.reg_mi(gflash, "u_core", gold_core)
	r.add_child(gflash)
	var gflash_mat := gflash.material_override
	var gpf := _pfield(r, 100, {"u_shape": 7, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.8, "u_spread": 2.2, "u_size": 0.24, "u_gravity": 0.45}, 1001, gold, Vector3(-1.9, 0.4, 0))
	var gpf_mat := _pfield_mat(gpf)
	# purple side: 3 stacked torus rings + pool + shards
	var tori: Array = []
	var torus_mats: Array = []
	for k in 3:
		var t := L.torus(1.02, 1.14, L.SH_SHIELD, {"u_color": purple, "u_core": purple_core, "u_seed": float(k) * 0.8})
		t.position = Vector3(1.9, 0.55 + float(k) * 0.48, 0)
		r.reg_mi(t, "u_color", purple)
		r.reg_mi(t, "u_core", purple_core)
		r.add_child(t)
		tori.append(t)
		torus_mats.append(t.material_override)
	var pool := L.flat(2.8, L.SH_SWIRL, {"u_mode": 2, "u_color": purple, "u_color2": purple_core, "u_seed": 2.1}, 0.05)
	pool.position = Vector3(1.9, 0.05, 0)
	r.reg_mi(pool, "u_color", purple)
	r.reg_mi(pool, "u_color2", purple_core)
	r.add_child(pool)
	var pool_mat := pool.material_override
	var pflash := L.billboard(2.0, L.SH_ORB, {"u_mode": 3, "u_color": purple, "u_core": purple_core})
	pflash.position = Vector3(1.9, 0.7, 0)
	r.reg_mi(pflash, "u_color", purple)
	r.reg_mi(pflash, "u_core", purple_core)
	r.add_child(pflash)
	var pflash_mat := pflash.material_override
	var ppf := _pfield(r, 100, {"u_shape": 7, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.8, "u_spread": 2.2, "u_size": 0.24, "u_gravity": 0.45}, 1002, purple_core, Vector3(1.9, 0.4, 0))
	var ppf_mat := _pfield_mat(ppf)
	_pfield(r, 120, {"u_shape": 1, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 2.6, "u_spread": 2.0, "u_size": 0.11, "u_gravity": 0.1}, 1003, Color(1.0, 0.9, 0.68))
	r.data = {
		"meteors": meteors, "meteor_mats": meteor_mats, "tori": tori, "torus_mats": torus_mats,
		"disc_mat": disc_mat, "gflash_mat": gflash_mat, "gpf_mat": gpf_mat,
		"pool_mat": pool_mat, "pflash_mat": pflash_mat, "ppf_mat": ppf_mat,
	}
	r.on_update = _upd_thunder_dual.bind(r)


func _upd_thunder_dual(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var meteors: Array = r.data["meteors"]
	var meteor_mats: Array = r.data["meteor_mats"]
	var tori: Array = r.data["tori"]
	var torus_mats: Array = r.data["torus_mats"]
	for i in 2:
		var x := -1.9 if i == 0 else 1.9
		var land := 0.28
		var mt := clampf(prog / land, 0.0, 1.0)
		var m := meteors[i] as Node3D
		if prog <= land:
			var e := mt * mt
			m.position = Vector3(lerpf(x * 2.2, x, e), lerpf(5.4, 0.3, e), lerpf(-1.3, 0.0, e))
			m.scale = Vector3(0.9, 3.2, 1.0) * size
			m.visible = true
		else:
			m.visible = false
		func_set(meteor_mats[i] as ShaderMaterial, "u_t", 0.16)
	var gt := clampf((prog - 0.24) / 0.72, 0.0, 1.0)
	func_set(r.data["disc_mat"] as ShaderMaterial, "u_t", gt)
	func_set(r.data["gflash_mat"] as ShaderMaterial, "u_t", gt)
	func_set(r.data["gpf_mat"] as ShaderMaterial, "u_t", gt)
	var pt := clampf((prog - 0.30) / 0.66, 0.0, 1.0)
	func_set(r.data["pool_mat"] as ShaderMaterial, "u_t", pt)
	func_set(r.data["pflash_mat"] as ShaderMaterial, "u_t", pt)
	func_set(r.data["ppf_mat"] as ShaderMaterial, "u_t", pt)
	for k in 3:
		func_set(torus_mats[k] as ShaderMaterial, "u_local_t", pt)
		(tori[k] as Node3D).rotation.y = float(r.elapsed) * (0.5 + float(k) * 0.2)
		(tori[k] as Node3D).scale = Vector3(size, size, size)


# --- E11 元素箭雨·炎霜同屏 ----------------------------------------------------

func _build_element_arrows() -> void:
	var r := _new_rig(10)
	var fire := Color(1.0, 0.48, 0.12)
	var fire_core := Color(1.0, 0.84, 0.48)
	var frost := Color(0.40, 0.74, 1.0)
	var frost_core := Color(0.90, 0.97, 1.0)
	var ember := L.flat(3.4, L.SH_RUNE, {"u_style": 6, "u_color": fire, "u_color2": fire_core, "u_seed": 0.6}, 0.04)
	ember.position = Vector3(-1.9, 0.04, 0)
	r.reg_mi(ember, "u_color", fire)
	r.reg_mi(ember, "u_color2", fire_core)
	r.reg_size(ember, Vector3(3.4, 3.4, 3.4))
	r.add_child(ember)
	var ember_mat := ember.material_override
	var rune := L.flat(3.4, L.SH_RUNE, {"u_style": 7, "u_color": frost, "u_color2": frost_core, "u_seed": 1.4}, 0.04)
	rune.position = Vector3(1.9, 0.04, 0)
	r.reg_mi(rune, "u_color", frost)
	r.reg_mi(rune, "u_color2", frost_core)
	r.reg_size(rune, Vector3(3.4, 3.4, 3.4))
	r.add_child(rune)
	var rune_mat := rune.material_override
	# falling arrows (cyclic rain)
	_pfield(r, 120, {"u_shape": 6, "u_motion": 2, "u_oneshot": 0.0, "u_radius": 1.8, "u_spread": 5.6, "u_size": 0.50, "u_aspect": 2.0, "u_speed": 1.1}, 1101, fire, Vector3(-1.9, 0.0, 0))
	_pfield(r, 120, {"u_shape": 6, "u_motion": 2, "u_oneshot": 0.0, "u_radius": 1.8, "u_spread": 5.6, "u_size": 0.50, "u_aspect": 2.0, "u_speed": 1.1}, 1102, frost, Vector3(1.9, 0.0, 0))
	_pfield(r, 90, {"u_shape": 1, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 1.4, "u_spread": 1.6, "u_size": 0.12, "u_gravity": 0.1}, 1103, Color(1.0, 0.70, 0.32), Vector3(-1.9, 0.0, 0))
	_pfield(r, 70, {"u_shape": 4, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 1.6, "u_spread": 1.8, "u_size": 0.18}, 1104, Color(0.80, 0.94, 1.0), Vector3(1.9, 0.0, 0))
	var fburst := _pfield(r, 90, {"u_shape": 1, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.3, "u_spread": 1.8, "u_size": 0.14, "u_gravity": 0.5}, 1105, fire_core, Vector3(-1.9, 0.25, 0))
	var iburst := _pfield(r, 70, {"u_shape": 7, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.3, "u_spread": 1.7, "u_size": 0.22, "u_gravity": 0.45}, 1106, frost_core, Vector3(1.9, 0.25, 0))
	var fglow := L.billboard(2.0, L.SH_ORB, {"u_mode": 0, "u_color": fire, "u_core": fire_core})
	fglow.position = Vector3(-1.9, 0.5, 0)
	r.reg_mi(fglow, "u_color", fire)
	r.reg_mi(fglow, "u_core", fire_core)
	r.add_child(fglow)
	var iglow := L.billboard(2.0, L.SH_ORB, {"u_mode": 0, "u_color": frost, "u_core": frost_core})
	iglow.position = Vector3(1.9, 0.5, 0)
	r.reg_mi(iglow, "u_color", frost)
	r.reg_mi(iglow, "u_core", frost_core)
	r.add_child(iglow)
	r.data = {
		"ember_mat": ember_mat, "rune_mat": rune_mat,
		"fburst_mat": _pfield_mat(fburst), "iburst_mat": _pfield_mat(iburst),
		"fglow_mat": fglow.material_override, "iglow_mat": iglow.material_override,
	}
	r.on_update = _upd_element_arrows.bind(r)


func _upd_element_arrows(prog: float, _size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var e := clampf(prog / 0.9, 0.0, 1.0)
	func_set(r.data["ember_mat"] as ShaderMaterial, "u_t", e)
	func_set(r.data["rune_mat"] as ShaderMaterial, "u_t", e)
	var b := clampf((prog - 0.30) / 0.65, 0.0, 1.0)
	func_set(r.data["fburst_mat"] as ShaderMaterial, "u_t", b)
	func_set(r.data["iburst_mat"] as ShaderMaterial, "u_t", b)
	func_set(r.data["fglow_mat"] as ShaderMaterial, "u_t", clampf((prog - 0.30) / 0.55, 0.0, 1.0))
	func_set(r.data["iglow_mat"] as ShaderMaterial, "u_t", clampf((prog - 0.30) / 0.55, 0.0, 1.0))


# --- E12 星蚀飞弹·黑核雷涡 ----------------------------------------------------

func _build_eclipse_missile() -> void:
	var r := _new_rig(11)
	# simple angled wall (opaque, same flat-shaded shader as characters)
	var wall_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.26, 3.2, 4.4)
	wall_mi.mesh = bm
	var wm := L.mat(L.SH_CHAR, {"u_base": Color(0.20, 0.22, 0.25)})
	wall_mi.material_override = wm
	wall_mi.position = Vector3(4.0, 1.6, -0.4)
	wall_mi.rotation.y = 0.0
	wall_mi.cast_shadow = L.NOSHADOW
	r.add_child(wall_mi)
	var colors := [Color(0.74, 0.36, 1.0), Color(1.0, 0.48, 0.16), Color(1.0, 0.30, 0.50), Color(1.0, 0.82, 0.28)]
	var starts := [0.03, 0.12, 0.21, 0.30]
	var caster := Vector3(-1.5, 1.05, 0.5)
	var missiles: Array = []
	var impacts: Array = []
	for i in 4:
		var c: Color = colors[i]
		var core := c.lerp(Color.WHITE, 0.55)
		var hit_pos := Vector3(3.72, 1.55 + (float(i) - 1.5) * 0.26, -1.70 + float(i) * 0.85)
		var mm := L.billboard(1.0, L.SH_ORB, {"u_mode": 2, "u_color": c, "u_core": core, "u_seed": float(i) * 0.9})
		mm.scale = Vector3(1.15, 1.15, 1.0)
		r.reg_mi(mm, "u_color", c)
		r.reg_mi(mm, "u_core", core)
		r.add_child(mm)
		var halo := L.billboard(0.8, L.SH_ORB, {"u_mode": 0, "u_color": c, "u_core": core})
		r.reg_mi(halo, "u_color", c)
		r.reg_mi(halo, "u_core", core)
		r.add_child(halo)
		var dark := L.sphere(0.16, L.SH_LAVA, {"u_mode": 1, "u_color": c, "u_dark": Color(0.06, 0.055, 0.06), "u_seed": float(i) * 1.7}, 12)
		dark.material_override = L.mat(L.SH_LAVA, {"u_mode": 1, "u_color": c, "u_dark": Color(0.06, 0.055, 0.06), "u_seed": float(i) * 1.7})
		r.reg(dark.material_override as ShaderMaterial, "u_color", c)
		r.add_child(dark)
		missiles.append({"ring": mm, "halo": halo, "dark": dark, "hit": hit_pos, "color": c})
		var iring := L.billboard(1.0, L.SH_ORB, {"u_mode": 2, "u_color": c, "u_core": core, "u_seed": float(i) * 1.3})
		iring.position = hit_pos
		iring.scale = Vector3(1.6, 1.6, 1.0)
		r.reg_mi(iring, "u_color", c)
		r.reg_mi(iring, "u_core", core)
		r.add_child(iring)
		var iglow := L.billboard(1.6, L.SH_ORB, {"u_mode": 0, "u_color": c, "u_core": core})
		iglow.position = hit_pos
		r.reg_mi(iglow, "u_color", c)
		r.reg_mi(iglow, "u_core", core)
		r.add_child(iglow)
		impacts.append([iring, iglow])
	var sparks := _pfield(r, 120, {"u_shape": 1, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.3, "u_spread": 1.8, "u_size": 0.13, "u_gravity": 0.45}, 1201, Color(1.0, 0.90, 0.72), Vector3(3.6, 1.5, -0.4))
	_pfield(r, 80, {"u_shape": 2, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.3, "u_spread": 2.0, "u_size": 0.22, "u_gravity": 0.4, "u_aspect": 1.8}, 1202, Color(0.88, 0.62, 1.0), Vector3(3.6, 1.5, -0.4))
	r.data = {
		"missiles": missiles, "impacts": impacts, "starts": starts, "colors": colors,
		"caster": caster, "sparks_mat": _pfield_mat(sparks), "wall": wall_mi,
	}
	r.on_update = _upd_eclipse_missile.bind(r)


func _upd_eclipse_missile(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var missiles: Array = r.data["missiles"]
	var impacts: Array = r.data["impacts"]
	var starts: Array = r.data["starts"]
	var caster: Vector3 = r.data["caster"]
	for i in missiles.size():
		var md: Dictionary = missiles[i]
		var st: float = float(starts[i])
		var span := 0.20
		var hit_t := st + span
		var mt := clampf((prog - st) / span, 0.0, 1.0)
		var ring := md["ring"] as Node3D
		var halo := md["halo"] as Node3D
		var dark := md["dark"] as Node3D
		var pos := caster.lerp(md["hit"] as Vector3, mt * mt * (3.0 - 2.0 * mt))
		var flying := prog >= st and prog <= hit_t
		ring.visible = flying
		halo.visible = flying
		dark.visible = flying
		ring.position = pos
		halo.position = pos
		dark.position = pos
		var s := size * (0.9 + 0.15 * sin(float(r.elapsed) * 14.0 + float(i)))
		ring.scale = Vector3(1.15, 1.15, 1.0) * s
		halo.scale = Vector3(0.95, 0.95, 1.0) * s
		dark.scale = Vector3(1.0, 1.0, 1.0) * s
		var it := clampf((prog - hit_t) / 0.42, 0.0, 1.0)
		var iring := (impacts[i] as Array)[0] as Node3D
		var iglow := (impacts[i] as Array)[1] as Node3D
		iring.visible = prog >= hit_t
		iglow.visible = prog >= hit_t
		var isz := (0.5 + 0.7 * sin(clampf(it / 0.3, 0.0, 1.0) * PI * 0.5)) * (1.0 - 0.4 * smoothstep(0.6, 1.0, it))
		iring.scale = Vector3(1.8, 1.8, 1.0) * size * isz
		iglow.scale = Vector3(1.8, 1.8, 1.0) * size * isz
		(iring.material_override as ShaderMaterial).set_shader_parameter("u_t", it)
		(iglow.material_override as ShaderMaterial).set_shader_parameter("u_t", it)
	func_set(r.data["sparks_mat"] as ShaderMaterial, "u_t", clampf((prog - 0.12) / 0.82, 0.0, 1.0))


# --- E13 金砂·五旋风阵 --------------------------------------------------------

func _build_gold_five() -> void:
	var r := _new_rig(12)
	var gold := Color(0.80, 0.56, 0.26)
	var core := Color(1.0, 0.86, 0.55)
	var vortex_mats: Array = []
	var vortex_nodes: Array = []
	var ring_mats: Array = []
	var glow_mats: Array = []
	for i in 5:
		var a := deg_to_rad(90.0 + float(i) * 72.0)
		var pos := Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5)
		var v := L.billboard(1.0, L.SH_VORTEX, {"u_mode": 0, "u_color": gold, "u_core": core, "u_seed": float(i) * 1.6})
		v.position = pos + Vector3(0, 1.35, 0)
		v.scale = Vector3(1.5, 2.5, 1.0)
		r.reg_mi(v, "u_color", gold)
		r.reg_mi(v, "u_core", core)
		r.add_child(v)
		vortex_mats.append(v.material_override)
		vortex_nodes.append(v)
		var ring := L.flat(1.7, L.SH_RUNE, {"u_style": 1, "u_color": gold, "u_color2": core, "u_seed": float(i)}, 0.04)
		ring.position = pos + Vector3(0, 0.04, 0)
		r.reg_mi(ring, "u_color", gold)
		r.reg_mi(ring, "u_color2", core)
		r.reg_size(ring, Vector3(1.7, 1.7, 1.7))
		r.add_child(ring)
		ring_mats.append(ring.material_override)
		var gl := L.billboard(1.2, L.SH_ORB, {"u_mode": 0, "u_color": gold, "u_core": core})
		gl.position = pos + Vector3(0, 0.35, 0)
		r.reg_mi(gl, "u_color", gold)
		r.reg_mi(gl, "u_core", core)
		r.reg_size(gl, Vector3(1.2, 1.2, 1.2))
		r.add_child(gl)
		glow_mats.append(gl.material_override)
		_pfield(r, 40, {"u_shape": 1, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 0.7, "u_spread": 2.2, "u_size": 0.10, "u_gravity": 0.1}, 1300 + i, Color(1.0, 0.88, 0.58), pos)
	_pfield(r, 100, {"u_shape": 0, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 2.8, "u_spread": 2.0, "u_size": 0.09}, 1350, Color(1.0, 0.86, 0.60))
	r.data = {"vortex_mats": vortex_mats, "vortex_nodes": vortex_nodes, "ring_mats": ring_mats, "glow_mats": glow_mats}
	r.on_update = _upd_gold_five.bind(r)


func _upd_gold_five(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var vortex_mats: Array = r.data["vortex_mats"]
	var vortex_nodes: Array = r.data["vortex_nodes"]
	var ring_mats: Array = r.data["ring_mats"]
	var glow_mats: Array = r.data["glow_mats"]
	for i in 5:
		var lt := clampf((prog - float(i) * 0.035) / 0.80, 0.0, 1.0)
		func_set(vortex_mats[i] as ShaderMaterial, "u_local_t", lt)
		var pulse := 1.0 + 0.06 * sin(float(r.elapsed) * 5.0 + float(i) * 1.3)
		(vortex_nodes[i] as Node3D).scale = Vector3(1.5, 2.5, 1.0) * size * pulse
		func_set(ring_mats[i] as ShaderMaterial, "u_t", lt)
		func_set(glow_mats[i] as ShaderMaterial, "u_t", lt)


# --- E14 金砂·ABC 三版同屏 ----------------------------------------------------

func _build_gold_abc() -> void:
	var r := _new_rig(13)
	var groups := [
		{"x": -3.7, "mode": 2, "col": Color(0.70, 0.64, 0.54), "core": Color(1.0, 0.94, 0.84), "label": "A 金沙流岚", "w": 0.95, "h": 1.70},
		{"x": 0.0, "mode": 0, "col": Color(1.0, 0.55, 0.12), "core": Color(1.0, 0.88, 0.50), "label": "B 黄金风暴", "w": 1.10, "h": 2.00},
		{"x": 3.7, "mode": 0, "col": Color(0.86, 0.80, 0.62), "core": Color(1.0, 0.98, 0.88), "label": "C 圣辉风域", "w": 0.78, "h": 2.25},
	]
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	font.allow_system_fallback = true
	var vortex_mats: Array = []
	var vortex_nodes: Array = []
	var ring_mats: Array = []
	var bases: Array = []
	var offsets := [Vector2(-0.55, -0.25), Vector2(0.55, -0.25), Vector2(-0.3, 0.5), Vector2(0.3, 0.5)]
	for gi in 3:
		var g: Dictionary = groups[gi]
		var gx: float = float(g["x"])
		for k in 4:
			var off: Vector2 = offsets[k]
			var c: Color = g["col"]
			var cc: Color = g["core"]
			var v := L.billboard(1.0, L.SH_VORTEX, {"u_mode": int(g["mode"]), "u_color": c, "u_core": cc, "u_seed": float(gi) * 2.1 + float(k) * 0.7})
			var w: float = float(g["w"])
			var h: float = float(g["h"])
			v.position = Vector3(gx + off.x, h * 0.5, off.y)
			v.scale = Vector3(w, h, 1.0)
			r.reg_mi(v, "u_color", c)
			r.reg_mi(v, "u_core", cc)
			r.add_child(v)
			vortex_mats.append(v.material_override)
			vortex_nodes.append(v)
			bases.append(Vector3(w, h, 1.0))
		var ring := L.flat(2.7, L.SH_RUNE, {"u_style": 1, "u_color": g["col"], "u_color2": g["core"], "u_seed": float(gi)}, 0.04)
		ring.position = Vector3(gx, 0.04, 0.1)
		r.reg_mi(ring, "u_color", g["col"])
		r.reg_mi(ring, "u_color2", g["core"])
		r.reg_size(ring, Vector3(2.7, 2.7, 2.7))
		r.add_child(ring)
		ring_mats.append(ring.material_override)
		var lbl := Label3D.new()
		lbl.text = str(g["label"])
		lbl.font = font
		lbl.font_size = 48
		lbl.pixel_size = 0.0045
		lbl.modulate = Color(1.0, 1.0, 1.0)
		lbl.outline_size = 8
		lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.75)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.position = Vector3(gx, 0.05, 1.35)
		r.add_child(lbl)
		_pfield(r, 80, {"u_shape": 0, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 0.9, "u_spread": 2.0, "u_size": 0.09}, 1400 + gi, (g["core"] as Color), Vector3(gx, 0.0, 0.1))
	r.data["vortex_mats"] = vortex_mats
	r.data["vortex_nodes"] = vortex_nodes
	r.data["ring_mats"] = ring_mats
	r.data["bases"] = bases
	r.on_update = _upd_gold_abc.bind(r)


func _upd_gold_abc(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var vortex_mats: Array = r.data["vortex_mats"]
	var vortex_nodes: Array = r.data["vortex_nodes"]
	var ring_mats: Array = r.data["ring_mats"]
	var bases: Array = r.data["bases"]
	for i in vortex_mats.size():
		var gi: int = int(floor(float(i) / 4.0))
		var k: int = i % 4
		var lt := clampf((prog - float(k) * 0.04 - float(gi) * 0.03) / 0.78, 0.0, 1.0)
		func_set(vortex_mats[i] as ShaderMaterial, "u_local_t", lt)
		var b: Vector3 = bases[i]
		var pulse := 1.0 + 0.07 * sin(float(r.elapsed) * 5.0 + float(i) * 1.1)
		(vortex_nodes[i] as Node3D).scale = Vector3(b.x, b.y, 1.0) * size * pulse
	for gi in 3:
		func_set(ring_mats[gi] as ShaderMaterial, "u_t", clampf((prog - float(gi) * 0.03) / 0.85, 0.0, 1.0))


# --- E15 星幕·五盾同屏 --------------------------------------------------------

func _build_five_shields() -> void:
	var r := _new_rig(14)
	var xs := [-3.6, -1.8, 0.0, 1.8, 3.6]
	var cols := [
		Color(1.0, 0.30, 0.62), Color(1.0, 0.74, 0.22), Color(0.28, 0.62, 1.0),
		Color(0.62, 0.34, 1.0), Color(0.85, 0.90, 1.0),
	]
	var shields: Array = []
	var shield_nodes: Array = []
	var rings: Array = []
	var clones: Array = []
	for i in 5:
		var c: Color = cols[i]
		var core := c.lerp(Color.WHITE, 0.7)
		var sp := L.sphere(1.0, L.SH_SHIELD, {"u_color": c, "u_core": core, "u_seed": float(i) * 1.4, "u_lightning": 1.0 if i == 3 else 0.0}, 22)
		sp.position = Vector3(float(xs[i]), 1.05, 0.0)
		r.reg_mi(sp, "u_color", c)
		r.reg_mi(sp, "u_core", core)
		r.add_child(sp)
		shields.append(sp.material_override)
		shield_nodes.append(sp)
		var ring := L.flat(1.9, L.SH_RUNE, {"u_style": 1, "u_color": c, "u_color2": core, "u_seed": float(i)}, 0.04)
		ring.position = Vector3(float(xs[i]), 0.04, 0.0)
		r.reg_mi(ring, "u_color", c)
		r.reg_mi(ring, "u_color2", core)
		r.reg_size(ring, Vector3(1.9, 1.9, 1.9))
		r.add_child(ring)
		rings.append(ring.material_override)
		if i != 2:
			var ch := AstraCharacter.create("mage")
			ch.position = Vector3(float(xs[i]), 0.0, 0.0)
			ch.set_phase(float(i) * 1.7)
			r.add_child(ch)
			clones.append(ch)
	var pf := _pfield(r, 160, {"u_shape": 1, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 4.8, "u_spread": 2.6, "u_size": 0.11, "u_speed": 1.0}, 1501, Color(1.0, 1.0, 1.0))
	L.set_instance_colors(pf, cols, 1)
	r.data = {"shields": shields, "shield_nodes": shield_nodes, "rings": rings, "clones": clones}
	r.on_update = _upd_five_shields.bind(r)


func _upd_five_shields(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var shields: Array = r.data["shields"]
	var shield_nodes: Array = r.data["shield_nodes"]
	var rings: Array = r.data["rings"]
	for i in 5:
		var lt := clampf((prog - float(i) * 0.04) / 0.74, 0.0, 1.0)
		func_set(shields[i] as ShaderMaterial, "u_local_t", lt)
		var pop := sin(clampf(lt / 0.18, 0.0, 1.0) * PI * 0.5)
		var out := 1.0 - smoothstep(0.80, 1.0, lt)
		(shield_nodes[i] as Node3D).scale = Vector3.ONE * maxf(0.001, pop * out) * size
		func_set(rings[i] as ShaderMaterial, "u_t", lt)


func tick_clones(dt: float) -> void:
	for r in rigs:
		if r.data.has("clones") and r.visible:
			for ch in r.data["clones"]:
				(ch as AstraCharacter).tick(dt)


# --- E16 三相·熔火燃身 --------------------------------------------------------

func _build_molten_body() -> void:
	var r := _new_rig(15)
	var fire := Color(1.0, 0.36, 0.06)
	var core := Color(1.0, 0.82, 0.34)
	var flame_mats: Array = []
	var flame_nodes: Array = []
	var defs := [
		Vector3(-0.42, 1.05, 0.12), Vector3(0.42, 1.05, 0.10), Vector3(-0.20, 0.85, -0.32),
		Vector3(0.26, 0.85, -0.34), Vector3(0.0, 1.15, 0.28), Vector3(-0.55, 1.0, -0.15),
		Vector3(0.55, 1.0, -0.15), Vector3(0.0, 1.25, -0.30),
	]
	var scales := [
		Vector3(0.65, 1.9, 1.0), Vector3(0.65, 1.9, 1.0), Vector3(0.58, 1.65, 1.0),
		Vector3(0.58, 1.65, 1.0), Vector3(0.72, 2.0, 1.0), Vector3(0.82, 2.1, 1.0),
		Vector3(0.82, 2.1, 1.0), Vector3(0.92, 2.3, 1.0),
	]
	for i in defs.size():
		var v := L.billboard(1.0, L.SH_VORTEX, {"u_mode": 1, "u_color": fire, "u_core": core, "u_seed": float(i) * 1.3 + 0.4})
		v.position = defs[i]
		v.scale = scales[i]
		r.reg_mi(v, "u_color", fire)
		r.reg_mi(v, "u_core", core)
		r.add_child(v)
		flame_mats.append(v.material_override)
		flame_nodes.append(v)
	var glow := L.flat(2.4, L.SH_RUNE, {"u_style": 1, "u_color": fire, "u_color2": core, "u_seed": 0.5}, 0.04)
	r.reg_mi(glow, "u_color", fire)
	r.reg_mi(glow, "u_color2", core)
	r.reg_size(glow, Vector3(2.4, 2.4, 2.4))
	r.add_child(glow)
	var glow_mat := glow.material_override
	_pfield(r, 160, {"u_shape": 1, "u_motion": 1, "u_oneshot": 0.0, "u_radius": 0.55, "u_spread": 2.2, "u_size": 0.10, "u_gravity": 0.12}, 1601, Color(1.0, 0.62, 0.24))
	_pfield(r, 80, {"u_shape": 0, "u_motion": 5, "u_oneshot": 0.0, "u_radius": 0.9, "u_spread": 1.6, "u_size": 0.08}, 1602, Color(1.0, 0.86, 0.5))
	r.data = {"flame_mats": flame_mats, "flame_nodes": flame_nodes, "scales": scales, "glow_mat": glow_mat}
	r.on_update = _upd_molten_body.bind(r)


func _upd_molten_body(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	var flame_mats: Array = r.data["flame_mats"]
	var flame_nodes: Array = r.data["flame_nodes"]
	var scales: Array = r.data["scales"]
	for i in flame_mats.size():
		var lt := clampf((prog - float(i) * 0.02) / 0.80, 0.0, 1.0)
		func_set(flame_mats[i] as ShaderMaterial, "u_local_t", lt)
		var b: Vector3 = scales[i]
		(flame_nodes[i] as Node3D).scale = Vector3(b.x, b.y, 1.0) * size
	func_set(r.data["glow_mat"] as ShaderMaterial, "u_t", prog)


# --- E17 焚震·裂地火浪 --------------------------------------------------------

func _build_burn_quake() -> void:
	var r := _new_rig(16)
	var red := Color(1.0, 0.24, 0.14)
	var orange := Color(1.0, 0.62, 0.22)
	var ring := L.flat(6.8, L.SH_RUNE, {"u_style": 4, "u_color": red, "u_color2": orange, "u_seed": 0.2}, 0.045)
	r.reg_mi(ring, "u_color", red)
	r.reg_mi(ring, "u_color2", orange)
	r.reg_size(ring, Vector3(6.8, 6.8, 6.8))
	r.add_child(ring)
	var ring_mat := ring.material_override
	var ember := L.flat(6.8, L.SH_RUNE, {"u_style": 8, "u_color": red, "u_color2": orange, "u_seed": 1.1}, 0.05)
	r.reg_mi(ember, "u_color", red)
	r.reg_mi(ember, "u_color2", orange)
	r.reg_size(ember, Vector3(6.8, 6.8, 6.8))
	r.add_child(ember)
	var ember_mat := ember.material_override
	var flash := L.billboard(2.8, L.SH_ORB, {"u_mode": 3, "u_color": orange, "u_core": Color(1.0, 0.92, 0.7)})
	flash.position = Vector3(0, 0.8, 0)
	r.reg_mi(flash, "u_color", orange)
	r.reg_mi(flash, "u_core", Color(1.0, 0.92, 0.7))
	r.add_child(flash)
	var flash_mat := flash.material_override
	# debris (rock + hot chunks via instance colours)
	var debris := _pfield(r, 260, {"u_shape": 8, "u_motion": 4, "u_oneshot": 1.0, "u_radius": 0.4, "u_spread": 3.2, "u_size": 0.34, "u_gravity": 1.9}, 1701, Color(1.0, 1.0, 1.0))
	var rock_cols := [Color(0.30, 0.28, 0.27), Color(0.45, 0.40, 0.37), Color(1.0, 0.36, 0.14), Color(0.85, 0.16, 0.08), Color(0.20, 0.19, 0.19), Color(1.0, 0.60, 0.24)]
	L.set_instance_colors(debris, rock_cols, 1)
	var debris_mat := _pfield_mat(debris)
	_pfield(r, 160, {"u_shape": 2, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.4, "u_spread": 4.0, "u_size": 0.26, "u_gravity": 0.7, "u_aspect": 1.7}, 1702, Color(1.0, 0.58, 0.22))
	_pfield(r, 120, {"u_shape": 3, "u_motion": 0, "u_oneshot": 1.0, "u_radius": 0.7, "u_spread": 3.2, "u_size": 0.26, "u_gravity": 0.5, "u_aspect": 1.6}, 1703, Color(1.0, 0.38, 0.14))
	# smoke puffs
	var smoke_mats: Array = []
	var smoke_nodes: Array = []
	var smoke_fire: Array = []
	for i in 7:
		var a := TAU * float(i) / 7.0 + 0.3
		var sm := L.billboard(2.8, L.SH_SMOKE, {"u_color": Color(0.16, 0.135, 0.125), "u_seed": float(i) * 1.7, "u_fire": 0.75})
		sm.position = Vector3(cos(a) * 0.9, 0.8, sin(a) * 0.9)
		r.reg_mi(sm)
		r.add_child(sm)
		smoke_mats.append(sm.material_override)
		smoke_nodes.append(sm)
		smoke_fire.append(a)
	r.data = {
		"ring_mat": ring_mat, "ember_mat": ember_mat, "flash_mat": flash_mat,
		"debris_mat": debris_mat, "smoke_mats": smoke_mats, "smoke_nodes": smoke_nodes,
		"smoke_angles": smoke_fire,
	}
	r.on_update = _upd_burn_quake.bind(r)


func _upd_burn_quake(prog: float, size: float, _trail: float, _amount: float, r: FxRig) -> void:
	func_set(r.data["ring_mat"] as ShaderMaterial, "u_t", prog)
	func_set(r.data["ember_mat"] as ShaderMaterial, "u_t", prog)
	func_set(r.data["flash_mat"] as ShaderMaterial, "u_t", clampf(prog / 0.8, 0.0, 1.0))
	func_set(r.data["debris_mat"] as ShaderMaterial, "u_t", clampf(prog / 0.9, 0.0, 1.0))
	var smoke_mats: Array = r.data["smoke_mats"]
	var smoke_nodes: Array = r.data["smoke_nodes"]
	var angles: Array = r.data["smoke_angles"]
	for i in smoke_mats.size():
		var a: float = float(angles[i])
		var t := clampf(prog, 0.0, 1.0)
		var rad := lerpf(0.6, 2.3, smoothstep(0.0, 0.7, t))
		(smoke_nodes[i] as Node3D).position = Vector3(cos(a) * rad, 0.75 + 0.35 * t, sin(a) * rad)
		(smoke_nodes[i] as Node3D).scale = Vector3.ONE * size * lerpf(0.8, 1.9, t)
		func_set(smoke_mats[i] as ShaderMaterial, "u_t", t)
		func_set(smoke_mats[i] as ShaderMaterial, "u_time", float(r.elapsed) + float(i) * 0.6)
