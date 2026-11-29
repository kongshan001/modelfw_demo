class_name PuddleField
extends RefCounted

# 低洼 mask（烘焙在 lowland.png，400×240，4px/texel）：
# 只有低洼处会积水；湿度足够时水面浮现，干燥后消失。
# CPU 侧只用于 UI 覆盖率与涟漪生成点判断，像素级形状由 ground.gdshader 采样。

const CELL := 16.0
const TOWN := Vector2(1600.0, 960.0)
const GATE_LO := 0.30
const GATE_HI := 0.48
const FILL_LO := 0.12
const FILL_HI := 0.70

var low_image: Image
var low_texture: ImageTexture
var cols: int
var rows: int
var low_cell: PackedFloat32Array
var _img_w := 1
var _img_h := 1


func _init(path := "res://assets/art/lowland.png") -> void:
	var tex: Texture2D = load(path)
	if tex != null:
		low_image = tex.get_image()
	if low_image == null:
		low_image = Image.create(320, 192, false, Image.FORMAT_L8)
		low_image.fill(Color(0, 0, 0, 1))
	_img_w = low_image.get_width()
	_img_h = low_image.get_height()
	low_texture = ImageTexture.create_from_image(low_image)
	cols = int(TOWN.x / CELL)
	rows = int(TOWN.y / CELL)
	low_cell.resize(cols * rows)
	for cy in rows:
		for cx in cols:
			var wx := (cx + 0.5) * CELL
			var wy := (cy + 0.5) * CELL
			var px := clampi(int(wx / TOWN.x * _img_w), 0, _img_w - 1)
			var py := clampi(int(wy / TOWN.y * _img_h), 0, _img_h - 1)
			low_cell[cy * cols + cx] = low_image.get_pixel(px, py).r


static func _smooth(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func wet_fill(wet: float) -> float:
	return _smooth(FILL_LO, FILL_HI, wet)


func gate(low: float, wet := 1.0) -> float:
	# 湿度下降时门槛抬高：浅水洼先干，深水洼最后消失。
	var shift := (1.0 - clampf(wet, 0.0, 1.0)) * 0.30
	return _smooth(GATE_LO + shift, GATE_HI + shift, low)


func coverage_at_world(pos: Vector2, wet: float) -> float:
	var uvx := clampf(pos.x / TOWN.x, 0.0, 1.0)
	var uvy := clampf(pos.y / TOWN.y, 0.0, 1.0)
	var px := clampi(int(uvx * _img_w), 0, _img_w - 1)
	var py := clampi(int(uvy * _img_h), 0, _img_h - 1)
	return gate(low_image.get_pixel(px, py).r, wet) * wet_fill(wet)


func coverage_at_cell(cx: int, cy: int, wet: float) -> float:
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return 0.0
	return gate(low_cell[cy * cols + cx], wet) * wet_fill(wet)


func coverage_in_rect(wet_field: WetField, rect: Rect2) -> float:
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
		for cx in range(x0, x1):
			var wx := (cx + 0.5) * CELL
			if wx < r.position.x or wx >= r.end.x:
				continue
			total += coverage_at_cell(cx, cy, wet_field.wet[cy * cols + cx])
			count += 1
	return total / float(maxi(1, count))


func full_wet_coverage(rect: Rect2) -> float:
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
		var wy2 := (cy + 0.5) * CELL
		if wy2 < r.position.y or wy2 >= r.end.y:
			continue
		for cx in range(x0, x1):
			var wx2 := (cx + 0.5) * CELL
			if wx2 < r.position.x or wx2 >= r.end.x:
				continue
			total += gate(low_cell[cy * cols + cx], 1.0)
			count += 1
	return total / float(maxi(1, count))


func low_variance() -> float:
	var mean := 0.0
	for v in low_cell:
		mean += v
	mean /= float(low_cell.size())
	var var_sum := 0.0
	for v in low_cell:
		var d := v - mean
		var_sum += d * d
	return var_sum / float(low_cell.size())


func low_at_world(pos: Vector2) -> float:
	var px := clampi(int(pos.x / TOWN.x * _img_w), 0, _img_w - 1)
	var py := clampi(int(pos.y / TOWN.y * _img_h), 0, _img_h - 1)
	return low_image.get_pixel(px, py).r
