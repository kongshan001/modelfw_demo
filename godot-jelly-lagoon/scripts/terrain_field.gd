class_name TerrainField
extends RefCounted
# 高度场 / 布局参数：方块边长 5.2、海平面 1.3、白沙泻湖深 0.3、蓝洞、岛、8 座珊瑚礁。
# 全部解析函数，不依赖节点；地形网格、深度贴图、水体 shader、smoke 共用同一套值。

const SIDE := 5.2
const HALF := 2.6
const SEA_Y := 1.3
const FLOOR_Y := 1.0
const LAGOON_DEPTH := 0.3

const BLUE_HOLE := Vector2(1.90, 1.90)
const BLUE_HOLE_R := 0.70
const BLUE_HOLE_EXTRA := 0.48

const ISLAND_CENTER := Vector2(-1.48, -1.48)
const ISLAND_BASE_R := 1.25
const ISLAND_PEAK := 0.62
const ISLAND_TOP_Y := FLOOR_Y + ISLAND_PEAK

# 木板栈桥：斜穿泻湖（岛边 → 前右侧，蓝洞之前）
const BOARDWALK_A := Vector2(-0.62, -0.62)
const BOARDWALK_B := Vector2(1.30, 0.84)
const BOARDWALK_DECK_Y := SEA_Y + 0.075

# 糖果色分层（切面）：世界 y 区间
const STRATA := [
	{"key": "sand", "name": "白沙层", "top": 1.00, "bottom": 0.66, "color": 0xF5E6C6, "note": "松软白沙与细碎贝壳屑"},
	{"key": "shells", "name": "贝壳层", "top": 0.66, "bottom": 0.56, "color": 0xF2CFC0, "note": "粉白贝壳与珍珠碎"},
	{"key": "caramel", "name": "焦糖层", "top": 0.56, "bottom": 0.30, "color": 0xD08A3F, "note": "琥珀焦糖旋纹"},
	{"key": "chocolate", "name": "巧克力层", "top": 0.30, "bottom": 0.0, "color": 0x4B2A20, "note": "深可可蛋糕底"},
]

var reefs: Array[Dictionary] = []

func _init() -> void:
	# 8 座珊瑚礁隆起：pos / 半径 / 隆起高度（位于水下、接近水面）
	reefs = [
		{"pos": Vector2(-1.75, 0.55), "r": 0.40, "h": 0.13},
		{"pos": Vector2(-0.35, 1.40), "r": 0.42, "h": 0.14},
		{"pos": Vector2(0.55, 1.98), "r": 0.34, "h": 0.11},
		{"pos": Vector2(-0.15, -1.85), "r": 0.40, "h": 0.13},
		{"pos": Vector2(0.95, -1.25), "r": 0.40, "h": 0.14},
		{"pos": Vector2(1.95, -0.55), "r": 0.38, "h": 0.12},
		{"pos": Vector2(2.20, 0.20), "r": 0.32, "h": 0.11},
		{"pos": Vector2(-2.05, 1.65), "r": 0.36, "h": 0.12},
	]

static func boardwalk_dir() -> Vector2:
	return (BOARDWALK_B - BOARDWALK_A).normalized()

static func boardwalk_perp() -> Vector2:
	var d := boardwalk_dir()
	return Vector2(-d.y, d.x)

static func boardwalk_length() -> float:
	return BOARDWALK_A.distance_to(BOARDWALK_B)

static func boardwalk_point(t: float) -> Vector2:
	return BOARDWALK_A.lerp(BOARDWALK_B, t)

static func boardwalk_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var ab := BOARDWALK_B - BOARDWALK_A
	var t := clampf((p - BOARDWALK_A).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var closest := BOARDWALK_A + ab * t
	return p.distance_to(closest)

func reef_mask(x: float, z: float) -> float:
	var best := 0.0
	var p := Vector2(x, z)
	for r in reefs:
		var d: float = p.distance_to(r["pos"])
		var rr: float = r["r"]
		if d < rr:
			best = maxf(best, 1.0 - smoothstep(0.0, rr, d))
	return best

func island_falloff(x: float, z: float) -> float:
	var di := Vector2(x, z).distance_to(ISLAND_CENTER)
	if di >= ISLAND_BASE_R:
		return 0.0
	return 1.0 - smoothstep(0.45, ISLAND_BASE_R, di)

func height_at(x: float, z: float) -> float:
	var h := FLOOR_Y
	# 泻湖底轻微沙纹
	h += 0.008 * sin(x * 4.1 + 0.7) * sin(z * 3.6 - 0.4)
	# 蓝洞：向前方角落下沉
	var db := Vector2(x, z).distance_to(BLUE_HOLE)
	var hole_t := 1.0 - smoothstep(0.10, BLUE_HOLE_R, db)
	h -= BLUE_HOLE_EXTRA * hole_t
	# 后左角沙岛
	var t := island_falloff(x, z)
	if t > 0.0:
		h += ISLAND_PEAK * pow(t, 0.85)
		h += 0.025 * sin(x * 6.0) * sin(z * 5.0) * t
	# 8 座珊瑚礁隆起
	var p := Vector2(x, z)
	for r in reefs:
		var d: float = p.distance_to(r["pos"])
		var rr: float = r["r"]
		if d < rr:
			var rt := 1.0 - smoothstep(0.0, rr, d)
			h += float(r["h"]) * pow(rt, 1.25)
	return h

func depth_at(x: float, z: float) -> float:
	return SEA_Y - height_at(x, z)

func normal_at(x: float, z: float) -> Vector3:
	var e := 0.02
	var hx0 := height_at(x - e, z)
	var hx1 := height_at(x + e, z)
	var hz0 := height_at(x, z - e)
	var hz1 := height_at(x, z + e)
	return Vector3(-(hx1 - hx0) / (2.0 * e), 1.0, -(hz1 - hz0) / (2.0 * e)).normalized()

func island_top_y() -> float:
	return height_at(ISLAND_CENTER.x, ISLAND_CENTER.y)

func blue_hole_depth() -> float:
	return SEA_Y - height_at(BLUE_HOLE.x, BLUE_HOLE.y)

func in_block(x: float, z: float, margin: float = 0.0) -> bool:
	return absf(x) <= HALF - margin and absf(z) <= HALF - margin
