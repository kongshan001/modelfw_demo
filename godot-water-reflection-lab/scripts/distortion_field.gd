class_name DistortionField
extends RefCounted

# 160×90 的涟漪扰动场（每 texel = 8 世界像素）。
# 点击 / 雨滴 / 鱼 / 角色脚步都写入同一张场；water shader 取梯度扰动倒影 UV，
# 并把环峰当作高光。CPU 只重建活跃环的包围盒，不做整图流体求解。
# 复用 GT-R04 的“固定池涟漪”思路，但改为高度场纹理，供倒影 UV 使用。

const W := 160
const H := 90
const WORLD := Vector2(1280.0, 720.0)
const CELL := 8.0
const MAX_RIPPLES := 26

var rings: Array = []
var texture: ImageTexture
var image: Image
var _data := PackedByteArray()
var _rng := RandomNumberGenerator.new()
var total_spawned := 0


func _init() -> void:
	_rng.seed = 20261204
	_data.resize(W * H)
	_data.fill(128)
	image = Image.create_from_data(W, H, false, Image.FORMAT_L8, _data)
	texture = ImageTexture.create_from_image(image)


func spawn(pos: Vector2, amp := 1.0, life := 1.8, speed := 36.0) -> void:
	if rings.size() >= MAX_RIPPLES:
		rings.pop_front()
	rings.append({
		"pos": pos,
		"age": 0.0,
		"life": maxf(0.25, life),
		"amp": clampf(amp, 0.0, 1.4),
		"speed": speed,
	})
	total_spawned += 1


func step(dt: float) -> void:
	if rings.is_empty():
		if not _is_flat():
			_data.fill(128)
			_push()
		return
	var keep: Array = []
	for r in rings:
		r["age"] = float(r["age"]) + dt
		if float(r["age"]) < float(r["life"]):
			keep.append(r)
	rings = keep
	_data.fill(128)
	for r in rings:
		_stamp_ring(r)
	_push()


func _stamp_ring(r: Dictionary) -> void:
	var age: float = r["age"]
	var life: float = r["life"]
	var amp: float = r["amp"]
	var speed: float = r["speed"]
	var radius := 3.0 + age * speed
	var width := 7.0
	var env := pow(clampf(1.0 - age / life, 0.0, 1.0), 1.6)
	var pos: Vector2 = r["pos"]
	var cells := radius + width
	var x0 := clampi(int((pos.x - cells) / CELL), 0, W - 1)
	var x1 := clampi(int((pos.x + cells) / CELL), 0, W - 1)
	var y0 := clampi(int((pos.y - cells) / CELL), 0, H - 1)
	var y1 := clampi(int((pos.y + cells) / CELL), 0, H - 1)
	var gain := 108.0 * amp * env
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var wx := (float(cx) + 0.5) * CELL
			var wy := (float(cy) + 0.5) * CELL
			var d := Vector2(wx - pos.x, wy - pos.y).length()
			var phase := (d - radius) / width
			if absf(phase) > 1.0:
				continue
			var wave := sin((phase + 1.0) * PI)
			# 中心轻微下陷，让波峰更像环形。
			var v := gain * wave
			var idx := cy * W + cx
			var nv := clampi(int(float(_data[idx]) + v), 0, 255)
			_data[idx] = nv


func _push() -> void:
	image = Image.create_from_data(W, H, false, Image.FORMAT_L8, _data)
	texture.update(image)


func _is_flat() -> bool:
	for i in range(0, _data.size(), 97):
		if _data[i] != 128:
			return false
	return true


func height_at(p: Vector2) -> float:
	var cx := clampi(int(p.x / CELL), 0, W - 1)
	var cy := clampi(int(p.y / CELL), 0, H - 1)
	return float(_data[cy * W + cx]) / 255.0


func active_count() -> int:
	return rings.size()


func has_activity() -> bool:
	return not rings.is_empty()


func peak() -> float:
	var m := 0
	for v in _data:
		m = maxi(m, absi(int(v) - 128))
	return float(m) / 127.0


func get_texture() -> Texture2D:
	return texture


func reset() -> void:
	rings.clear()
	_data.fill(128)
	_push()


func stats() -> Dictionary:
	return {
		"size": [W, H],
		"active": rings.size(),
		"spawned": total_spawned,
	}
