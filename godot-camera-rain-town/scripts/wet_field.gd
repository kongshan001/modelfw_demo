class_name WetField
extends RefCounted

# 空间湿度场：1600×960 镇子分成 100×60 个 16px 格。
# 只有“正在下雨的格子”湿润（+1/wet_seconds 每秒），离开雨区/停雨后
# 以 1/dry_seconds 每秒晾干。这样相机外的地面保持干的。

const CELL := 16.0
const TOWN := Vector2(1600.0, 960.0)

var cols: int
var rows: int
var wet: PackedFloat32Array
var texture: ImageTexture

var _image: Image
var _bytes: PackedByteArray
var _dirty := true


func _init() -> void:
	cols = int(TOWN.x / CELL)
	rows = int(TOWN.y / CELL)
	wet.resize(cols * rows)
	wet.fill(0.0)
	_image = Image.create(cols, rows, false, Image.FORMAT_RGBA8)
	_image.fill(Color(0, 0, 0, 1))
	_bytes = PackedByteArray()
	_bytes.resize(cols * rows * 4)
	texture = ImageTexture.create_from_image(_image)
	commit()


func step(dt: float, raining: bool, rect: Rect2, wet_seconds: float, dry_seconds: float) -> void:
	if dt <= 0.0:
		return
	var wet_rate := dt / maxf(0.05, wet_seconds)
	var dry_rate := dt / maxf(0.5, dry_seconds)
	var r := rect.intersection(Rect2(Vector2.ZERO, TOWN))
	var any_rain := raining and r.size.x > 0.0 and r.size.y > 0.0
	var rx0 := r.position.x
	var ry0 := r.position.y
	var rx1 := r.end.x
	var ry1 := r.end.y
	var c := cols
	for cy in rows:
		var cell_top := cy * CELL
		var cell_bot := cell_top + CELL
		var in_row := any_rain and cell_bot > ry0 and cell_top < ry1
		var base := cy * c
		for cx in c:
			var i := base + cx
			var cell_l := cx * CELL
			var cell_r := cell_l + CELL
			# 任何与雨区相交的格子都算“淋到”，避免视口边缘出现 16px 干边。
			var inside := in_row and cell_r > rx0 and cell_l < rx1
			if inside:
				var v := wet[i] + wet_rate
				wet[i] = 1.0 if v > 1.0 else v
			elif wet[i] > 0.0:
				var v := wet[i] - dry_rate
				wet[i] = 0.0 if v < 0.0 else v
	_dirty = true


func commit() -> void:
	if not _dirty:
		return
	var o := 0
	for i in wet.size():
		var v := int(wet[i] * 255.0 + 0.5)
		_bytes[o] = v
		_bytes[o + 1] = 0
		_bytes[o + 2] = 0
		_bytes[o + 3] = 255
		o += 4
	_image.set_data(cols, rows, false, Image.FORMAT_RGBA8, _bytes)
	texture.update(_image)
	_dirty = false


func get_texture() -> ImageTexture:
	return texture


func get_at_world(pos: Vector2) -> float:
	var cx := clampi(int(pos.x / CELL), 0, cols - 1)
	var cy := clampi(int(pos.y / CELL), 0, rows - 1)
	return wet[cy * cols + cx]


func average_in_rect(rect: Rect2) -> float:
	var r := rect.intersection(Rect2(Vector2.ZERO, TOWN))
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return 0.0
	var x0 := clampi(int(floor(r.position.x / CELL)), 0, cols - 1)
	var y0 := clampi(int(floor(r.position.y / CELL)), 0, rows - 1)
	var x1 := clampi(int(ceil(r.end.x / CELL)), 0, cols)
	var y1 := clampi(int(ceil(r.end.y / CELL)), 0, rows)
	var total := 0.0
	var count := 0
	for cy in range(y0, y1):
		var wy := (cy + 0.5) * CELL
		if wy < r.position.y or wy >= r.end.y:
			continue
		var base := cy * cols
		for cx in range(x0, x1):
			var wx := (cx + 0.5) * CELL
			if wx < r.position.x or wx >= r.end.x:
				continue
			total += wet[base + cx]
			count += 1
	return total / float(maxi(1, count))


func average_all() -> float:
	var total := 0.0
	for v in wet:
		total += v
	return total / float(wet.size())


func max_value() -> float:
	var m := 0.0
	for v in wet:
		if v > m:
			m = v
	return m


func set_all(value: float) -> void:
	wet.fill(clampf(value, 0.0, 1.0))
	_dirty = true
	commit()


func set_rect(rect: Rect2, value: float) -> void:
	var r := rect.intersection(Rect2(Vector2.ZERO, TOWN))
	var value_c := clampf(value, 0.0, 1.0)
	for cy in rows:
		var wy := (cy + 0.5) * CELL
		if wy < r.position.y or wy >= r.end.y:
			continue
		var base := cy * cols
		for cx in cols:
			var wx := (cx + 0.5) * CELL
			if wx >= r.position.x and wx < r.end.x:
				wet[base + cx] = value_c
	_dirty = true
	commit()


func clear() -> void:
	set_all(0.0)
