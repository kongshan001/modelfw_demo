class_name SidePose
extends RefCounted

# 程序化骨骼分段补间：关键姿势（通道角度）→ FK 关节点 → 运行时矢量绘制。
# 约定（正面向右，原点=脚底，y 向下为负的屏幕坐标）：
#   limb_dir(deg) = (sin, cos)：0°=正下方，90°=正前方(+x)，180°=正上方，-90°=正后方。
#   torso 为自竖直向前的倾角（+ 前倾）；spin 绕髋部整体旋转（翻转/回旋斩）。
# 手臂角度相对躯干；腿角度相对竖直向下。

const HERO_RIG := {
	"torso_len": 48.0, "neck": 16.0, "head_r": 14.0,
	"arm_u": 24.0, "arm_f": 24.0, "thigh": 35.0, "shin": 37.0, "blade": 76.0,
}
const BRUTE_RIG := {
	"torso_len": 46.0, "neck": 10.0, "head_r": 22.0,
	"arm_u": 22.0, "arm_f": 22.0, "thigh": 18.0, "shin": 16.0, "blade": 0.0,
}
const ELITE_RIG := {
	"torso_len": 58.0, "neck": 12.0, "head_r": 26.0,
	"arm_u": 28.0, "arm_f": 28.0, "thigh": 22.0, "shin": 20.0, "blade": 0.0,
}

const HERO_BASE := {
	"hip_h": 78.0, "hip_x": 0.0, "torso": 5.0, "head": -2.0, "spin": 0.0, "squash": 1.0,
	"arm_fu": 26.0, "arm_ff": 44.0, "arm_bu": -24.0, "arm_bf": 48.0,
	"leg_ft": 14.0, "leg_fs": -14.0, "leg_bt": -14.0, "leg_bs": 0.0,
	"blade": -35.0,
}
const BRUTE_BASE := {
	"hip_h": 34.0, "hip_x": 0.0, "torso": 10.0, "head": -4.0, "spin": 0.0, "squash": 1.0,
	"arm_fu": 20.0, "arm_ff": 25.0, "arm_bu": -20.0, "arm_bf": 25.0,
	"leg_ft": 12.0, "leg_fs": -10.0, "leg_bt": -12.0, "leg_bs": -6.0,
	"blade": 0.0,
}
const ELITE_BASE := {
	"hip_h": 46.0, "hip_x": 0.0, "torso": 8.0, "head": -4.0, "spin": 0.0, "squash": 1.0,
	"arm_fu": 18.0, "arm_ff": 28.0, "arm_bu": -18.0, "arm_bf": 28.0,
	"leg_ft": 12.0, "leg_fs": -10.0, "leg_bt": -12.0, "leg_bs": -6.0,
	"blade": 0.0,
}

const CHANNELS := [
	"hip_h", "hip_x", "torso", "head", "spin", "squash",
	"arm_fu", "arm_ff", "arm_bu", "arm_bf",
	"leg_ft", "leg_fs", "leg_bt", "leg_bs", "blade",
]

static var _hero_anims: Dictionary = {}
static var _enemy_anims: Dictionary = {}


static func limb_dir(deg: float) -> Vector2:
	var r := deg_to_rad(deg)
	return Vector2(sin(r), cos(r))


static func _k(t: float, p: Dictionary, ease: String = "smooth") -> Dictionary:
	return {"t": t, "p": p, "ease": ease}


static func _ease(u: float, kind: String) -> float:
	match kind:
		"linear":
			return u
		"out":
			return 1.0 - (1.0 - u) * (1.0 - u)
		"in":
			return u * u
		_:
			return u * u * (3.0 - 2.0 * u)


static func sample(keys: Array, t: float, base: Dictionary) -> Dictionary:
	# 返回合并了 base 默认值的完整通道字典。
	var out: Dictionary = base.duplicate()
	if keys.is_empty():
		return out
	var first: Dictionary = keys[0]
	if t <= float(first["t"]):
		_merge(out, first["p"])
		return out
	var last: Dictionary = keys[keys.size() - 1]
	if t >= float(last["t"]):
		_merge(out, last["p"])
		return out
	for i in range(keys.size() - 1):
		var a: Dictionary = keys[i]
		var b: Dictionary = keys[i + 1]
		var ta: float = float(a["t"])
		var tb: float = float(b["t"])
		if t >= ta and t <= tb:
			var span: float = maxf(tb - ta, 0.0001)
			var u: float = (t - ta) / span
			var e: float = _ease(u, str(b.get("ease", "smooth")))
			var pa: Dictionary = a["p"]
			var pb: Dictionary = b["p"]
			for ch in CHANNELS:
				var va: float = float(pa.get(ch, base.get(ch, 0.0)))
				var vb: float = float(pb.get(ch, base.get(ch, 0.0)))
				out[ch] = lerpf(va, vb, e)
			return out
	return out


static func _merge(out: Dictionary, p: Dictionary) -> void:
	for ch in CHANNELS:
		if p.has(ch):
			out[ch] = float(p[ch])


# ---------------- 主角动画表 ----------------

static func hero_anims() -> Dictionary:
	if not _hero_anims.is_empty():
		return _hero_anims
	var A: Dictionary = {}

	A["idle"] = {"loop": true, "dur": 2.4, "keys": [
		_k(0.0, {}),
		_k(1.2, {"hip_h": 76.0, "torso": 8.0, "head": -4.0, "arm_fu": 30.0, "arm_ff": 42.0,
			"arm_bu": -18.0, "blade": -30.0}),
		_k(2.4, {}),
	]}

	A["run"] = {"loop": true, "dur": 0.46, "keys": [
		_k(0.0, {"torso": 18.0, "hip_h": 71.0, "head": -8.0,
			"leg_ft": 44.0, "leg_fs": -28.0, "leg_bt": -40.0, "leg_bs": -10.0,
			"arm_fu": -50.0, "arm_ff": 55.0, "arm_bu": 55.0, "arm_bf": 50.0, "blade": 20.0}, "linear"),
		_k(0.115, {"torso": 16.0, "hip_h": 79.0, "head": -6.0,
			"leg_ft": 8.0, "leg_fs": -58.0, "leg_bt": -28.0, "leg_bs": -30.0,
			"arm_fu": -10.0, "arm_ff": 60.0, "arm_bu": 20.0, "arm_bf": 60.0, "blade": 0.0}, "linear"),
		_k(0.23, {"torso": 18.0, "hip_h": 71.0, "head": -8.0,
			"leg_ft": -40.0, "leg_fs": -10.0, "leg_bt": 44.0, "leg_bs": -28.0,
			"arm_fu": 55.0, "arm_ff": 50.0, "arm_bu": -50.0, "arm_bf": 55.0, "blade": -20.0}, "linear"),
		_k(0.345, {"torso": 16.0, "hip_h": 79.0, "head": -6.0,
			"leg_ft": -28.0, "leg_fs": -30.0, "leg_bt": 8.0, "leg_bs": -58.0,
			"arm_fu": 20.0, "arm_ff": 60.0, "arm_bu": -10.0, "arm_bf": 60.0, "blade": -10.0}, "linear"),
		_k(0.46, {"torso": 18.0, "hip_h": 71.0, "head": -8.0,
			"leg_ft": 44.0, "leg_fs": -28.0, "leg_bt": -40.0, "leg_bs": -10.0,
			"arm_fu": -50.0, "arm_ff": 55.0, "arm_bu": 55.0, "arm_bf": 50.0, "blade": 20.0}, "linear"),
	]}

	A["turn"] = {"loop": false, "dur": 0.10, "keys": [
		_k(0.0, {"torso": -12.0, "hip_h": 66.0, "head": 5.0,
			"leg_ft": 34.0, "leg_fs": -30.0, "leg_bt": -24.0, "leg_bs": -30.0,
			"arm_fu": -34.0, "arm_ff": 36.0, "arm_bu": 45.0, "arm_bf": 30.0, "blade": 10.0, "squash": 0.97}),
		_k(0.06, {"torso": 2.0, "hip_h": 70.0, "leg_ft": 22.0, "leg_fs": -26.0,
			"leg_bt": -20.0, "leg_bs": -18.0, "arm_fu": 4.0, "arm_ff": 40.0, "blade": -8.0}),
		_k(0.10, {"torso": 10.0, "hip_h": 74.0}),
	]}

	A["jump"] = {"loop": false, "dur": 0.30, "keys": [
		_k(0.0, {"hip_h": 82.0, "torso": 6.0, "squash": 1.06,
			"leg_ft": 30.0, "leg_fs": -66.0, "leg_bt": -12.0, "leg_bs": -74.0,
			"arm_fu": 60.0, "arm_ff": 20.0, "arm_bu": -70.0, "arm_bf": 30.0, "blade": -20.0}, "out"),
		_k(0.12, {"hip_h": 80.0, "torso": 3.0, "squash": 1.0,
			"leg_ft": 22.0, "leg_fs": -54.0, "leg_bt": -20.0, "leg_bs": -62.0,
			"arm_fu": 42.0, "arm_ff": 30.0, "arm_bu": -50.0, "arm_bf": 40.0, "blade": -10.0}),
		_k(0.30, {"hip_h": 80.0, "torso": 2.0,
			"leg_ft": 22.0, "leg_fs": -50.0, "leg_bt": -22.0, "leg_bs": -58.0,
			"arm_fu": 40.0, "arm_ff": 32.0, "arm_bu": -48.0, "arm_bf": 42.0, "blade": -10.0}),
	]}

	A["fall"] = {"loop": true, "dur": 0.36, "keys": [
		_k(0.0, {"hip_h": 80.0, "torso": -4.0, "head": 4.0,
			"leg_ft": 26.0, "leg_fs": -34.0, "leg_bt": -30.0, "leg_bs": -42.0,
			"arm_fu": 75.0, "arm_ff": 20.0, "arm_bu": -65.0, "arm_bf": 30.0, "blade": -35.0}),
		_k(0.18, {"hip_h": 81.0, "torso": -2.0, "leg_ft": 30.0, "leg_fs": -28.0,
			"leg_bt": -26.0, "leg_bs": -36.0, "arm_fu": 82.0, "arm_bu": -72.0}),
		_k(0.36, {"hip_h": 80.0, "torso": -4.0, "head": 4.0,
			"leg_ft": 26.0, "leg_fs": -34.0, "leg_bt": -30.0, "leg_bs": -42.0,
			"arm_fu": 75.0, "arm_ff": 20.0, "arm_bu": -65.0, "arm_bf": 30.0, "blade": -35.0}),
	]}

	A["land"] = {"loop": false, "dur": 0.12, "keys": [
		_k(0.0, {"hip_h": 58.0, "torso": 20.0, "head": -10.0, "squash": 0.92,
			"leg_ft": 34.0, "leg_fs": -72.0, "leg_bt": -30.0, "leg_bs": -68.0,
			"arm_fu": 48.0, "arm_ff": 36.0, "arm_bu": -40.0, "arm_bf": 48.0, "blade": -20.0}, "out"),
		_k(0.12, {"hip_h": 72.0, "torso": 10.0, "head": -4.0, "squash": 1.0,
			"leg_ft": 22.0, "leg_fs": -28.0, "leg_bt": -18.0, "leg_bs": -14.0,
			"arm_fu": 30.0, "arm_ff": 42.0, "arm_bu": -24.0, "arm_bf": 46.0, "blade": -32.0}),
	]}

	A["dash"] = {"loop": false, "dur": 0.22, "keys": [
		_k(0.0, {"hip_h": 62.0, "hip_x": -4.0, "torso": 40.0, "head": -22.0, "squash": 0.96,
			"leg_ft": 52.0, "leg_fs": -58.0, "leg_bt": -58.0, "leg_bs": -12.0,
			"arm_fu": -78.0, "arm_ff": 18.0, "arm_bu": 70.0, "arm_bf": 30.0, "blade": 30.0}, "out"),
		_k(0.12, {"hip_h": 60.0, "hip_x": -4.0, "torso": 44.0, "head": -24.0,
			"leg_ft": 54.0, "leg_fs": -54.0, "leg_bt": -60.0, "leg_bs": -10.0,
			"arm_fu": -82.0, "arm_ff": 14.0, "arm_bu": 74.0, "arm_bf": 28.0, "blade": 34.0}, "linear"),
		_k(0.22, {"hip_h": 66.0, "hip_x": 0.0, "torso": 30.0, "head": -16.0,
			"leg_ft": 44.0, "leg_fs": -46.0, "leg_bt": -44.0, "leg_bs": -16.0,
			"arm_fu": -50.0, "arm_ff": 26.0, "arm_bu": 50.0, "arm_bf": 36.0, "blade": 16.0}),
	]}

	A["atk1"] = {"loop": false, "dur": 0.30, "keys": [
		_k(0.0, {"hip_h": 72.0, "torso": -14.0, "head": 6.0,
			"arm_fu": -55.0, "arm_ff": 70.0, "arm_bu": 30.0, "arm_bf": 60.0,
			"leg_ft": 28.0, "leg_fs": -30.0, "leg_bt": -26.0, "leg_bs": -12.0, "blade": -80.0}, "out"),
		_k(0.07, {"hip_h": 70.0, "torso": 14.0, "head": -10.0,
			"arm_fu": 55.0, "arm_ff": 20.0, "arm_bu": -30.0, "arm_bf": 50.0,
			"leg_ft": 42.0, "leg_fs": -36.0, "leg_bt": -34.0, "leg_bs": -6.0, "blade": 0.0}, "linear"),
		_k(0.14, {"hip_h": 70.0, "torso": 22.0, "head": -12.0,
			"arm_fu": 92.0, "arm_ff": 8.0, "arm_bu": -50.0, "arm_bf": 40.0, "blade": 10.0}, "out"),
		_k(0.30, {"hip_h": 76.0, "torso": 8.0, "arm_fu": 30.0, "arm_ff": 40.0, "blade": -30.0,
			"leg_ft": 18.0, "leg_fs": -16.0, "leg_bt": -16.0, "leg_bs": -4.0}),
	]}

	A["atk2"] = {"loop": false, "dur": 0.30, "keys": [
		_k(0.0, {"hip_h": 72.0, "torso": 18.0, "head": -8.0,
			"arm_fu": 98.0, "arm_ff": 40.0, "arm_bu": -30.0, "arm_bf": 40.0,
			"leg_ft": 36.0, "leg_fs": -38.0, "leg_bt": -30.0, "leg_bs": -8.0, "blade": 70.0}, "out"),
		_k(0.07, {"hip_h": 70.0, "torso": 2.0, "head": -8.0,
			"arm_fu": 40.0, "arm_ff": 20.0, "arm_bu": -34.0, "arm_bf": 44.0, "blade": -20.0}, "linear"),
		_k(0.14, {"hip_h": 72.0, "torso": -14.0, "head": 4.0,
			"arm_fu": -40.0, "arm_ff": 40.0, "arm_bu": 50.0, "arm_bf": 50.0, "blade": -70.0}, "out"),
		_k(0.30, {"hip_h": 76.0, "torso": 6.0, "arm_fu": 30.0, "arm_ff": 40.0, "blade": -30.0,
			"leg_ft": 18.0, "leg_fs": -16.0, "leg_bt": -16.0, "leg_bs": -4.0}),
	]}

	A["atk3"] = {"loop": false, "dur": 0.38, "keys": [
		_k(0.0, {"hip_h": 56.0, "torso": 24.0, "head": -6.0, "squash": 0.96,
			"leg_ft": 38.0, "leg_fs": -72.0, "leg_bt": -34.0, "leg_bs": -64.0,
			"arm_fu": -30.0, "arm_ff": 70.0, "arm_bu": 20.0, "arm_bf": 50.0, "blade": 60.0}, "out"),
		_k(0.09, {"hip_h": 84.0, "torso": -6.0, "head": -6.0, "squash": 1.04,
			"leg_ft": 12.0, "leg_fs": -8.0, "leg_bt": -16.0, "leg_bs": -6.0,
			"arm_fu": 120.0, "arm_ff": 15.0, "arm_bu": -50.0, "arm_bf": 40.0, "blade": -10.0}, "out"),
		_k(0.19, {"hip_h": 88.0, "torso": -10.0, "head": -4.0, "squash": 1.0,
			"leg_ft": 8.0, "leg_fs": -4.0, "leg_bt": -20.0, "leg_bs": -20.0,
			"arm_fu": 160.0, "arm_ff": 6.0, "arm_bu": -40.0, "arm_bf": 40.0, "blade": -20.0}),
		_k(0.38, {"hip_h": 74.0, "torso": 8.0, "arm_fu": 40.0, "arm_ff": 40.0, "blade": -30.0,
			"leg_ft": 18.0, "leg_fs": -14.0, "leg_bt": -16.0, "leg_bs": -4.0}),
	]}

	A["atk4"] = {"loop": false, "dur": 0.46, "keys": [
		_k(0.0, {"hip_h": 60.0, "torso": 20.0, "head": -6.0,
			"arm_fu": -50.0, "arm_ff": 60.0, "arm_bu": 30.0, "arm_bf": 50.0,
			"leg_ft": 36.0, "leg_fs": -60.0, "leg_bt": -34.0, "leg_bs": -50.0, "blade": 50.0}, "out"),
		_k(0.10, {"spin": -90.0, "hip_h": 70.0, "torso": 10.0, "squash": 0.98,
			"arm_fu": 85.0, "arm_ff": 5.0, "arm_bu": 60.0, "arm_bf": 20.0, "blade": 15.0,
			"leg_ft": 30.0, "leg_fs": -30.0, "leg_bt": -30.0, "leg_bs": -20.0}, "linear"),
		_k(0.18, {"spin": -270.0, "hip_h": 70.0, "torso": 12.0,
			"arm_fu": 90.0, "arm_ff": 4.0, "blade": 12.0,
			"leg_ft": 32.0, "leg_fs": -28.0, "leg_bt": -28.0, "leg_bs": -18.0}, "linear"),
		_k(0.24, {"spin": -360.0, "hip_h": 66.0, "torso": 16.0, "head": -10.0,
			"arm_fu": 98.0, "arm_ff": 5.0, "blade": 16.0, "squash": 0.97,
			"leg_ft": 42.0, "leg_fs": -42.0, "leg_bt": -38.0, "leg_bs": -14.0}, "out"),
		_k(0.33, {"spin": -360.0, "hip_h": 66.0, "torso": 12.0, "arm_fu": 66.0, "arm_ff": 24.0, "blade": 0.0,
			"leg_ft": 34.0, "leg_fs": -30.0, "leg_bt": -26.0, "leg_bs": -12.0}),
		_k(0.46, {"spin": -360.0, "hip_h": 76.0, "torso": 8.0, "arm_fu": 30.0, "arm_ff": 40.0, "blade": -30.0,
			"leg_ft": 18.0, "leg_fs": -14.0, "leg_bt": -16.0, "leg_bs": -4.0}),
	]}

	A["air_atk"] = {"loop": false, "dur": 0.28, "keys": [
		_k(0.0, {"hip_h": 80.0, "torso": -12.0, "head": 4.0,
			"leg_ft": 34.0, "leg_fs": -56.0, "leg_bt": -28.0, "leg_bs": -64.0,
			"arm_fu": -60.0, "arm_ff": 50.0, "arm_bu": -40.0, "arm_bf": 30.0, "blade": -60.0}, "out"),
		_k(0.06, {"hip_h": 78.0, "torso": 22.0, "head": -10.0,
			"leg_ft": 50.0, "leg_fs": -40.0, "leg_bt": -36.0, "leg_bs": -50.0,
			"arm_fu": 95.0, "arm_ff": 15.0, "arm_bu": -30.0, "arm_bf": 40.0, "blade": 30.0}, "out"),
		_k(0.13, {"hip_h": 78.0, "torso": 28.0, "arm_fu": 115.0, "arm_ff": 10.0, "blade": 50.0}),
		_k(0.28, {"hip_h": 80.0, "torso": 8.0, "arm_fu": 60.0, "arm_ff": 30.0, "blade": 10.0,
			"leg_ft": 30.0, "leg_fs": -44.0, "leg_bt": -24.0, "leg_bs": -52.0}),
	]}

	A["heavy"] = {"loop": false, "dur": 0.58, "keys": [
		_k(0.0, {}),
		_k(0.20, {"hip_h": 72.0, "torso": -10.0, "head": 8.0,
			"arm_fu": 150.0, "arm_ff": 10.0, "arm_bu": 120.0, "arm_bf": 30.0, "blade": -25.0,
			"leg_ft": 24.0, "leg_fs": -20.0, "leg_bt": -22.0, "leg_bs": -8.0}, "out"),
		_k(0.24, {"hip_h": 68.0, "torso": 6.0, "arm_fu": 110.0, "arm_ff": 10.0, "arm_bu": 90.0,
			"arm_bf": 20.0, "blade": 0.0}, "linear"),
		_k(0.30, {"hip_h": 56.0, "torso": 34.0, "head": -14.0, "squash": 0.95,
			"leg_ft": 48.0, "leg_fs": -64.0, "leg_bt": -42.0, "leg_bs": -26.0,
			"arm_fu": 80.0, "arm_ff": 10.0, "arm_bu": 70.0, "arm_bf": 20.0, "blade": 20.0}, "out"),
		_k(0.40, {"hip_h": 56.0, "torso": 30.0, "arm_fu": 84.0, "arm_ff": 8.0, "blade": 22.0}),
		_k(0.58, {"hip_h": 74.0, "torso": 8.0, "arm_fu": 36.0, "arm_ff": 40.0, "blade": -25.0,
			"leg_ft": 18.0, "leg_fs": -14.0, "leg_bt": -16.0, "leg_bs": -4.0}),
	]}

	A["plunge"] = {"loop": true, "dur": 0.32, "keys": [
		_k(0.0, {"hip_h": 80.0, "torso": 28.0, "head": -14.0,
			"leg_ft": -20.0, "leg_fs": -50.0, "leg_bt": -40.0, "leg_bs": -60.0,
			"arm_fu": 115.0, "arm_ff": 0.0, "arm_bu": 30.0, "arm_bf": 40.0, "blade": 70.0}),
		_k(0.16, {"hip_h": 81.0, "torso": 31.0, "arm_fu": 118.0, "blade": 74.0}),
		_k(0.32, {"hip_h": 80.0, "torso": 28.0, "arm_fu": 115.0, "blade": 70.0,
			"arm_ff": 0.0, "leg_ft": -20.0, "leg_fs": -50.0, "leg_bt": -40.0, "leg_bs": -60.0}),
	]}

	A["ult"] = {"loop": false, "dur": 1.35, "keys": [
		_k(0.0, {"hip_h": 66.0, "torso": -6.0, "head": 6.0,
			"arm_fu": -50.0, "arm_ff": 80.0, "arm_bu": 40.0, "arm_bf": 70.0,
			"leg_ft": 22.0, "leg_fs": -26.0, "leg_bt": -20.0, "leg_bs": -12.0, "blade": -100.0}, "out"),
		_k(0.20, {"hip_h": 62.0, "torso": -2.0, "head": 4.0, "squash": 0.97,
			"arm_fu": -40.0, "arm_ff": 76.0, "arm_bu": 30.0, "arm_bf": 66.0, "blade": -95.0}),
		_k(0.28, {"hip_h": 70.0, "torso": 22.0, "head": -12.0, "squash": 1.0,
			"arm_fu": 90.0, "arm_ff": 6.0, "arm_bu": -45.0, "arm_bf": 40.0, "blade": 10.0,
			"leg_ft": 42.0, "leg_fs": -36.0, "leg_bt": -32.0, "leg_bs": -10.0}, "out"),
		_k(0.40, {"hip_h": 72.0, "torso": -12.0, "head": 4.0,
			"arm_fu": -45.0, "arm_ff": 50.0, "arm_bu": 55.0, "arm_bf": 50.0, "blade": -50.0}, "out"),
		_k(0.52, {"hip_h": 70.0, "torso": 20.0, "head": -10.0,
			"arm_fu": 100.0, "arm_ff": 5.0, "arm_bu": -50.0, "arm_bf": 40.0, "blade": 15.0}, "out"),
		_k(0.64, {"hip_h": 72.0, "torso": -8.0, "head": 2.0,
			"arm_fu": -35.0, "arm_ff": 45.0, "arm_bu": 60.0, "arm_bf": 45.0, "blade": -40.0}, "out"),
		_k(0.76, {"spin": -120.0, "hip_h": 70.0, "torso": 14.0, "head": -8.0,
			"arm_fu": 90.0, "arm_ff": 0.0, "arm_bu": 60.0, "arm_bf": 20.0, "blade": 5.0,
			"leg_ft": 36.0, "leg_fs": -30.0, "leg_bt": -36.0, "leg_bs": -16.0}, "linear"),
		_k(0.86, {"spin": -260.0, "hip_h": 69.0, "torso": 18.0, "arm_fu": 95.0, "arm_ff": 4.0, "blade": 10.0}, "linear"),
		_k(0.94, {"spin": -360.0, "hip_h": 64.0, "torso": 20.0, "head": -12.0, "squash": 0.96,
			"arm_fu": 98.0, "arm_ff": 5.0, "arm_bu": 50.0, "arm_bf": 20.0, "blade": 14.0,
			"leg_ft": 46.0, "leg_fs": -42.0, "leg_bt": -40.0, "leg_bs": -14.0}, "out"),
		_k(1.10, {"spin": -360.0, "hip_h": 62.0, "torso": 24.0, "head": -12.0, "squash": 0.97,
			"arm_fu": 106.0, "arm_ff": 4.0, "arm_bu": 40.0, "arm_bf": 24.0, "blade": 20.0}),
		_k(1.35, {"spin": -360.0, "hip_h": 76.0, "torso": 8.0, "head": -2.0, "squash": 1.0,
			"arm_fu": 34.0, "arm_ff": 42.0, "arm_bu": -24.0, "arm_bf": 46.0, "blade": -30.0,
			"leg_ft": 18.0, "leg_fs": -14.0, "leg_bt": -16.0, "leg_bs": -4.0}),
	]}

	A["hurt"] = {"loop": false, "dur": 0.28, "keys": [
		_k(0.0, {"hip_h": 70.0, "torso": -26.0, "head": 14.0,
			"arm_fu": 110.0, "arm_ff": 20.0, "arm_bu": -70.0, "arm_bf": 30.0,
			"leg_ft": 30.0, "leg_fs": -20.0, "leg_bt": -30.0, "leg_bs": -30.0, "blade": 30.0}, "out"),
		_k(0.14, {"hip_h": 70.0, "torso": -22.0, "head": 10.0, "arm_fu": 100.0, "blade": 20.0}),
		_k(0.28, {"hip_h": 74.0, "torso": -6.0, "head": 2.0,
			"arm_fu": 44.0, "arm_ff": 40.0, "arm_bu": -30.0, "arm_bf": 44.0, "blade": -26.0,
			"leg_ft": 18.0, "leg_fs": -14.0, "leg_bt": -16.0, "leg_bs": -4.0}),
	]}

	A["dead"] = {"loop": false, "dur": 1.20, "keys": [
		_k(0.0, {"hip_h": 66.0, "torso": -24.0, "head": 12.0,
			"arm_fu": 100.0, "arm_ff": 20.0, "arm_bu": -70.0, "arm_bf": 30.0,
			"leg_ft": 26.0, "leg_fs": -16.0, "leg_bt": -28.0, "leg_bs": -24.0, "blade": 20.0}, "out"),
		_k(0.32, {"spin": -82.0, "hip_h": 22.0, "torso": 0.0, "head": 0.0,
			"arm_fu": 60.0, "arm_ff": 20.0, "arm_bu": -40.0, "arm_bf": 30.0, "blade": 20.0,
			"leg_ft": 10.0, "leg_fs": -10.0, "leg_bt": -10.0, "leg_bs": -6.0}),
		_k(1.20, {"spin": -82.0, "hip_h": 22.0, "torso": 0.0, "head": 0.0,
			"arm_fu": 60.0, "arm_ff": 20.0, "arm_bu": -40.0, "arm_bf": 30.0, "blade": 20.0,
			"leg_ft": 10.0, "leg_fs": -10.0, "leg_bt": -10.0, "leg_bs": -6.0}),
	]}

	_hero_anims = A
	return A


static func sample_hero(anim: String, t: float) -> Dictionary:
	var anims: Dictionary = hero_anims()
	var data: Dictionary = anims.get(anim, anims["idle"])
	var dur: float = float(data["dur"])
	var tt: float = t
	if bool(data["loop"]) and dur > 0.0001:
		tt = fposmod(t, dur)
	else:
		tt = clampf(t, 0.0, dur)
	return sample(data["keys"], tt, HERO_BASE)


# ---------------- 敌人动画 ----------------

static func enemy_anims() -> Dictionary:
	if not _enemy_anims.is_empty():
		return _enemy_anims
	var A: Dictionary = {}

	A["idle"] = {"loop": true, "dur": 2.0, "keys": [
		_k(0.0, {}),
		_k(1.0, {"hip_h": 32.0, "torso": 14.0, "head": -8.0, "arm_fu": 24.0, "arm_bu": -24.0}),
		_k(2.0, {}),
	]}

	A["walk"] = {"loop": true, "dur": 0.62, "keys": [
		_k(0.0, {"torso": 14.0, "hip_h": 33.0,
			"leg_ft": 30.0, "leg_fs": -20.0, "leg_bt": -30.0, "leg_bs": -6.0,
			"arm_fu": -25.0, "arm_ff": 20.0, "arm_bu": 35.0, "arm_bf": 20.0, "head": -6.0}, "linear"),
		_k(0.155, {"torso": 12.0, "hip_h": 36.0, "leg_ft": 0.0, "leg_fs": -20.0, "leg_bt": 0.0, "leg_bs": -20.0,
			"arm_fu": 5.0, "arm_bu": 5.0}, "linear"),
		_k(0.31, {"torso": 14.0, "hip_h": 33.0,
			"leg_ft": -30.0, "leg_fs": -6.0, "leg_bt": 30.0, "leg_bs": -20.0,
			"arm_fu": 35.0, "arm_ff": 20.0, "arm_bu": -25.0, "arm_bf": 20.0, "head": -6.0}, "linear"),
		_k(0.465, {"torso": 12.0, "hip_h": 36.0, "leg_ft": 0.0, "leg_fs": -20.0, "leg_bt": 0.0, "leg_bs": -20.0,
			"arm_fu": 5.0, "arm_bu": 5.0}, "linear"),
		_k(0.62, {"torso": 14.0, "hip_h": 33.0,
			"leg_ft": 30.0, "leg_fs": -20.0, "leg_bt": -30.0, "leg_bs": -6.0,
			"arm_fu": -25.0, "arm_ff": 20.0, "arm_bu": 35.0, "arm_bf": 20.0, "head": -6.0}, "linear"),
	]}

	# windup/slam 用归一化时间 0..1
	A["windup"] = {"loop": false, "dur": 1.0, "keys": [
		_k(0.0, {"torso": 12.0, "arm_fu": 30.0, "arm_ff": 25.0, "arm_bu": -10.0, "arm_bf": 25.0}, "out"),
		_k(0.55, {"hip_h": 32.0, "torso": -10.0, "head": 6.0,
			"arm_fu": 150.0, "arm_ff": 20.0, "arm_bu": 150.0, "arm_bf": 20.0}),
		_k(1.0, {"hip_h": 29.0, "torso": -18.0, "head": 8.0,
			"arm_fu": 168.0, "arm_ff": 8.0, "arm_bu": 168.0, "arm_bf": 8.0, "squash": 1.04}),
	]}

	A["slam"] = {"loop": false, "dur": 1.0, "keys": [
		_k(0.0, {"hip_h": 30.0, "torso": 30.0, "head": -10.0, "squash": 0.93,
			"arm_fu": 86.0, "arm_ff": 10.0, "arm_bu": 80.0, "arm_bf": 10.0,
			"leg_ft": 28.0, "leg_fs": -22.0, "leg_bt": -26.0, "leg_bs": -10.0}, "out"),
		_k(0.25, {"hip_h": 28.0, "torso": 34.0, "arm_fu": 92.0, "arm_ff": 8.0, "arm_bu": 86.0, "arm_bf": 8.0}),
		_k(1.0, {"torso": 14.0, "hip_h": 34.0, "arm_fu": 30.0, "arm_ff": 25.0, "arm_bu": -10.0, "arm_bf": 25.0},
			"smooth"),
	]}

	A["hitstun"] = {"loop": false, "dur": 0.5, "keys": [
		_k(0.0, {"hip_h": 36.0, "torso": -26.0, "head": 12.0,
			"arm_fu": 60.0, "arm_ff": 30.0, "arm_bu": 60.0, "arm_bf": 20.0,
			"leg_ft": 22.0, "leg_fs": -8.0, "leg_bt": -18.0, "leg_bs": -14.0}, "out"),
		_k(0.2, {"hip_h": 35.0, "torso": -18.0, "head": 8.0}),
		_k(0.5, {"torso": 10.0, "hip_h": 34.0, "arm_fu": 20.0, "arm_ff": 25.0, "arm_bu": -20.0, "arm_bf": 25.0}),
	]}

	A["air"] = {"loop": true, "dur": 0.4, "keys": [
		_k(0.0, {"hip_h": 34.0, "torso": -30.0, "head": 10.0,
			"arm_fu": 110.0, "arm_ff": 20.0, "arm_bu": 110.0, "arm_bf": 20.0,
			"leg_ft": 35.0, "leg_fs": -30.0, "leg_bt": 20.0, "leg_bs": -30.0}),
		_k(0.2, {"hip_h": 34.0, "torso": -22.0, "arm_fu": 100.0, "arm_bu": 100.0, "head": 6.0}),
		_k(0.4, {"hip_h": 34.0, "torso": -30.0, "head": 10.0,
			"arm_fu": 110.0, "arm_ff": 20.0, "arm_bu": 110.0, "arm_bf": 20.0,
			"leg_ft": 35.0, "leg_fs": -30.0, "leg_bt": 20.0, "leg_bs": -30.0}),
	]}

	A["stagger"] = {"loop": false, "dur": 0.9, "keys": [
		_k(0.0, {"hip_h": 28.0, "torso": 26.0, "head": -14.0,
			"arm_fu": 10.0, "arm_ff": 30.0, "arm_bu": 5.0, "arm_bf": 30.0,
			"leg_ft": 28.0, "leg_fs": -50.0, "leg_bt": -28.0, "leg_bs": -46.0}, "out"),
		_k(0.3, {"hip_h": 26.0, "torso": 30.0, "head": -16.0}),
		_k(0.9, {"hip_h": 34.0, "torso": 10.0, "head": -4.0,
			"arm_fu": 20.0, "arm_ff": 25.0, "arm_bu": -20.0, "arm_bf": 25.0,
			"leg_ft": 12.0, "leg_fs": -10.0, "leg_bt": -12.0, "leg_bs": -6.0}),
	]}

	A["dead"] = {"loop": false, "dur": 0.85, "keys": [
		_k(0.0, {"hip_h": 36.0, "torso": -26.0, "head": 12.0,
			"arm_fu": 70.0, "arm_ff": 20.0, "arm_bu": 70.0, "arm_bf": 20.0}, "out"),
		_k(0.35, {"spin": -78.0, "hip_h": 24.0, "torso": 0.0, "head": 0.0,
			"arm_fu": 70.0, "arm_ff": 10.0, "arm_bu": -50.0, "arm_bf": 20.0,
			"leg_ft": 15.0, "leg_fs": -10.0, "leg_bt": -10.0, "leg_bs": -5.0}),
		_k(0.85, {"spin": -78.0, "hip_h": 24.0, "torso": 0.0, "head": 0.0,
			"arm_fu": 70.0, "arm_ff": 10.0, "arm_bu": -50.0, "arm_bf": 20.0,
			"leg_ft": 15.0, "leg_fs": -10.0, "leg_bt": -10.0, "leg_bs": -5.0}),
	]}

	_enemy_anims = A
	return A


static func sample_enemy(kind: String, anim: String, t: float) -> Dictionary:
	var anims: Dictionary = enemy_anims()
	var data: Dictionary = anims.get(anim, anims["idle"])
	var dur: float = float(data["dur"])
	var tt: float = t
	if bool(data["loop"]) and dur > 0.0001:
		tt = fposmod(t, dur)
	else:
		tt = clampf(t, 0.0, dur)
	var base: Dictionary = BRUTE_BASE if kind == "brute" else ELITE_BASE
	var p: Dictionary = sample(data["keys"], tt, base)
	if kind == "elite":
		# 精英更大：髋高 +12（按精英骨架比例微调）
		p["hip_h"] = float(p["hip_h"]) + 12.0
		p["torso"] = float(p["torso"]) + 2.0
	return p


static func enemy_rig(kind: String) -> Dictionary:
	if kind == "elite":
		return ELITE_RIG
	return BRUTE_RIG


# ---------------- FK ----------------

static func fk(pose: Dictionary, rig: Dictionary) -> Dictionary:
	var hip_h: float = float(pose.get("hip_h", 78.0))
	var hip_x: float = float(pose.get("hip_x", 0.0))
	var torso_deg: float = float(pose.get("torso", 5.0))
	var head_deg: float = float(pose.get("head", 0.0))
	var spin: float = float(pose.get("spin", 0.0))
	var squash: float = float(pose.get("squash", 1.0))

	var torso_len: float = float(rig.get("torso_len", 48.0))
	var neck: float = float(rig.get("neck", 16.0))
	var arm_u: float = float(rig.get("arm_u", 24.0))
	var arm_f: float = float(rig.get("arm_f", 24.0))
	var thigh: float = float(rig.get("thigh", 35.0))
	var shin: float = float(rig.get("shin", 37.0))
	var blade_len: float = float(rig.get("blade", 76.0))

	var hip := Vector2(hip_x, -hip_h)
	var torso_dir := limb_dir(180.0 - torso_deg)
	var shoulder := hip + torso_dir * torso_len
	var head_c := shoulder + limb_dir(180.0 + head_deg - torso_deg) * neck

	var arm_fu: float = float(pose.get("arm_fu", 26.0))
	var arm_ff: float = float(pose.get("arm_ff", 44.0))
	var arm_bu: float = float(pose.get("arm_bu", -24.0))
	var arm_bf: float = float(pose.get("arm_bf", 48.0))
	var elbow_f := shoulder + limb_dir(arm_fu - torso_deg) * arm_u
	var hand_f := elbow_f + limb_dir(arm_fu + arm_ff - torso_deg) * arm_f
	var elbow_b := shoulder + limb_dir(arm_bu - torso_deg) * arm_u
	var hand_b := elbow_b + limb_dir(arm_bu + arm_bf - torso_deg) * arm_f

	var leg_ft: float = float(pose.get("leg_ft", 14.0))
	var leg_fs: float = float(pose.get("leg_fs", -14.0))
	var leg_bt: float = float(pose.get("leg_bt", -14.0))
	var leg_bs: float = float(pose.get("leg_bs", 0.0))
	var knee_f := hip + limb_dir(leg_ft) * thigh
	var ankle_f := knee_f + limb_dir(leg_ft + leg_fs) * shin
	var knee_b := hip + limb_dir(leg_bt) * thigh
	var ankle_b := knee_b + limb_dir(leg_bt + leg_bs) * shin

	var blade_deg: float = arm_fu + arm_ff + float(pose.get("blade", -35.0)) - torso_deg
	var blade_dir := limb_dir(blade_deg)
	var blade_tip := hand_f + blade_dir * blade_len

	var pts: Array[Vector2] = [
		hip, shoulder, head_c, elbow_f, hand_f, elbow_b, hand_b,
		knee_f, ankle_f, knee_b, ankle_b, blade_tip,
	]
	if absf(spin) > 0.01:
		for i in range(pts.size()):
			pts[i] = hip + (pts[i] - hip).rotated(deg_to_rad(spin))
		blade_dir = blade_dir.rotated(deg_to_rad(spin))
	if absf(squash - 1.0) > 0.001:
		for i in range(pts.size()):
			pts[i] = Vector2(pts[i].x, pts[i].y * squash)

	return {
		"hip": pts[0], "shoulder": pts[1], "head": pts[2],
		"elbow_f": pts[3], "hand_f": pts[4], "elbow_b": pts[5], "hand_b": pts[6],
		"knee_f": pts[7], "ankle_f": pts[8], "knee_b": pts[9], "ankle_b": pts[10],
		"blade_dir": blade_dir, "blade_tip": pts[11],
		"torso_deg": torso_deg, "head_deg": head_deg, "squash": squash,
	}
