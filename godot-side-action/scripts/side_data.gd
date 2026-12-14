class_name SideData
extends RefCounted

# 全部可调参数集中在这里：世界/区域/平台/敌人/招式表/玩家常量。
# 打击感参数参考 docs/game-feel-hit-impact-playbook.md 的分级范围（轻 33–67ms / 中 67–117ms /
# 重 133–217ms / 终结封顶 333ms）。

const VIEW_W := 1280.0
const VIEW_H := 720.0
const STAGE_W := 4200.0
const GROUND_Y := 540.0
const PLAYER_SPAWN_X := 220.0

# ---- 色板（原创） ----
const C_CYAN := Color(0.56, 0.93, 1.0)
const C_TEAL := Color(0.47, 0.93, 0.80)
const C_GOLD := Color(1.0, 0.79, 0.42)
const C_CRIMSON := Color(1.0, 0.35, 0.45)
const C_MAGENTA := Color(1.0, 0.48, 0.88)
const C_WHITE := Color(0.98, 0.99, 1.0)
const C_EMBER := Color(1.0, 0.56, 0.26)

const ZONES := [
	{"x0": 0.0, "x1": 1500.0, "name": "岚山 · 秋", "sub": "白日 · 云海楼阁"},
	{"x0": 1500.0, "x1": 3000.0, "name": "镜湖 · 月", "sub": "月夜 · 红枫静水"},
	{"x0": 3000.0, "x1": 4200.0, "name": "暮寺 · 落霞", "sub": "落日 · 金纹石台"},
]

# 单向平台（可跳上；从下方穿过）
const PLATFORMS := [
	{"x": 900.0, "y": 428.0, "w": 210.0},
	{"x": 1720.0, "y": 420.0, "w": 230.0},
	{"x": 2320.0, "y": 392.0, "w": 200.0},
	{"x": 3100.0, "y": 420.0, "w": 240.0},
	{"x": 3600.0, "y": 400.0, "w": 220.0},
]

const ENEMY_SPAWNS := [
	{"kind": "brute", "x": 800.0},
	{"kind": "wisp", "x": 1250.0},
	{"kind": "brute", "x": 1850.0},
	{"kind": "brute", "x": 2330.0},
	{"kind": "wisp", "x": 2660.0},
	{"kind": "elite", "x": 3330.0},
	{"kind": "wisp", "x": 3660.0},
	{"kind": "brute", "x": 3890.0},
]

# ---- 玩家常量 ----
const P_MAX_HP := 100.0
const P_RUN_SPEED := 380.0
const P_ACCEL := 2600.0
const P_DECEL := 3400.0
const P_AIR_ACCEL := 1900.0
const P_AIR_SPEED := 360.0
const P_TURN_TIME := 0.09
const P_TURN_DECEL := 4300.0
const P_JUMP_VEL := -760.0
const P_GRAVITY := 2100.0
const P_FALL_MAX := 1080.0
const P_JUMP_CUT_VEL := -260.0
const P_COYOTE := 0.09
const P_JUMP_BUFFER := 0.12
const P_LAND_TIME := 0.10
const P_DASH_SPEED := 920.0
const P_DASH_TIME := 0.22
const P_DASH_IFRAMES := 0.18
const P_DASH_CD := 0.55
const P_BUFFER_TIME := 0.15
const P_HURT_TIME := 0.28
const P_HURT_IFRAMES := 0.70
const P_RESPAWN_TIME := 1.20
const P_ENERGY_MAX := 100.0
const P_ENERGY_START := 40.0
const P_COMBO_TIMEOUT := 2.0
const P_BODY_HALF_W := 26.0
const P_BODY_H := 132.0

# ---- 玩家招式表 ----
# hit_start/hit_end：判定窗（秒）；chain：可接下一段轻击时刻；cancel：可被冲刺/跳/重击取消时刻。
const ATTACKS := {
	"atk1": {
		"name": "绯斩·一", "dur": 0.30, "hit_start": 0.06, "hit_end": 0.13,
		"damage": 12, "hitstun": 0.26, "kb": 200.0, "launch": 0.0,
		"hitstop": 0.045, "trauma": 0.10, "energy": 8.0,
		"chain": 0.15, "cancel": 0.19, "range": 108.0, "back": 0.0, "height": 138.0,
		"arc_color": C_CYAN, "arc_radius": 104.0, "arc_start": -70.0, "arc_sweep": 150.0,
		"arc_width": 34.0, "arc_life": 0.18, "lunge": 70.0, "poise_dmg": 14.0, "big": false,
	},
	"atk2": {
		"name": "绯斩·二", "dur": 0.30, "hit_start": 0.06, "hit_end": 0.13,
		"damage": 14, "hitstun": 0.28, "kb": 230.0, "launch": 0.0,
		"hitstop": 0.055, "trauma": 0.12, "energy": 8.0,
		"chain": 0.15, "cancel": 0.19, "range": 112.0, "back": 0.0, "height": 142.0,
		"arc_color": C_GOLD, "arc_radius": 108.0, "arc_start": -115.0, "arc_sweep": 165.0,
		"arc_width": 34.0, "arc_life": 0.18, "lunge": 70.0, "poise_dmg": 16.0, "big": false,
	},
	"atk3": {
		"name": "挑月·三", "dur": 0.38, "hit_start": 0.08, "hit_end": 0.16,
		"damage": 18, "hitstun": 0.50, "kb": 130.0, "launch": -560.0,
		"hitstop": 0.085, "trauma": 0.18, "energy": 10.0,
		"chain": 0.21, "cancel": 0.25, "range": 112.0, "back": 0.0, "height": 178.0,
		"arc_color": C_TEAL, "arc_radius": 118.0, "arc_start": 65.0, "arc_sweep": -175.0,
		"arc_width": 36.0, "arc_life": 0.22, "lunge": 50.0, "poise_dmg": 20.0, "big": false,
	},
	"atk4": {
		"name": "落星·四", "dur": 0.46, "hit_start": 0.11, "hit_end": 0.22,
		"damage": 26, "hitstun": 0.55, "kb": 520.0, "launch": -200.0,
		"hitstop": 0.14, "trauma": 0.32, "energy": 12.0,
		"chain": 0.0, "cancel": 0.34, "range": 128.0, "back": 22.0, "height": 172.0,
		"arc_color": C_CRIMSON, "arc_radius": 132.0, "arc_start": -150.0, "arc_sweep": 325.0,
		"arc_width": 40.0, "arc_life": 0.26, "lunge": 120.0, "poise_dmg": 28.0, "big": true,
	},
	"air_atk": {
		"name": "空斩", "dur": 0.28, "hit_start": 0.05, "hit_end": 0.12,
		"damage": 14, "hitstun": 0.34, "kb": 150.0, "launch": -80.0,
		"hitstop": 0.05, "trauma": 0.10, "energy": 6.0,
		"chain": 0.13, "cancel": 0.17, "range": 114.0, "back": 0.0, "height": 152.0,
		"arc_color": C_CYAN, "arc_radius": 108.0, "arc_start": -80.0, "arc_sweep": 170.0,
		"arc_width": 34.0, "arc_life": 0.17, "lunge": 40.0, "poise_dmg": 14.0, "big": false,
		"air_chain_max": 2,
	},
	"heavy": {
		"name": "崩山", "dur": 0.58, "hit_start": 0.23, "hit_end": 0.33,
		"damage": 34, "hitstun": 0.70, "kb": 620.0, "launch": -260.0,
		"hitstop": 0.18, "trauma": 0.50, "energy": 16.0,
		"chain": 0.0, "cancel": 0.42, "range": 152.0, "back": 14.0, "height": 186.0,
		"arc_color": C_GOLD, "arc_radius": 156.0, "arc_start": -140.0, "arc_sweep": 245.0,
		"arc_width": 52.0, "arc_life": 0.28, "lunge": 150.0, "poise_dmg": 32.0, "big": true,
		"zoom_punch": 0.03,
	},
	"plunge": {
		"name": "坠星", "dur": 0.24, "hit_start": 0.0, "hit_end": 0.05,
		"damage": 30, "hitstun": 0.65, "kb": 480.0, "launch": -240.0,
		"hitstop": 0.17, "trauma": 0.45, "energy": 12.0,
		"chain": 0.0, "cancel": 0.16, "range": 140.0, "back": 140.0, "height": 120.0,
		"arc_color": C_EMBER, "arc_radius": 140.0, "arc_start": 0.0, "arc_sweep": 360.0,
		"arc_width": 42.0, "arc_life": 0.26, "lunge": 0.0, "poise_dmg": 28.0, "big": true,
		"zoom_punch": 0.03,
	},
	"ult_tick": {
		"name": "绯月·千鸟", "dur": 0.12, "hit_start": 0.0, "hit_end": 0.12,
		"damage": 16, "hitstun": 0.45, "kb": 100.0, "launch": -140.0,
		"hitstop": 0.03, "trauma": 0.10, "energy": 0.0,
		"chain": 0.0, "cancel": 0.0, "range": 320.0, "back": 320.0, "height": 240.0,
		"arc_color": C_CYAN, "arc_radius": 150.0, "arc_start": -110.0, "arc_sweep": 220.0,
		"arc_width": 38.0, "arc_life": 0.22, "lunge": 0.0, "poise_dmg": 18.0, "big": false,
	},
	"ult_final": {
		"name": "绯月·千鸟·终", "dur": 0.12, "hit_start": 0.0, "hit_end": 0.12,
		"damage": 46, "hitstun": 0.90, "kb": 700.0, "launch": -420.0,
		"hitstop": 0.33, "trauma": 0.85, "energy": 0.0,
		"chain": 0.0, "cancel": 0.0, "range": 380.0, "back": 380.0, "height": 280.0,
		"arc_color": C_CRIMSON, "arc_radius": 210.0, "arc_start": -170.0, "arc_sweep": 345.0,
		"arc_width": 70.0, "arc_life": 0.40, "lunge": 0.0, "poise_dmg": 60.0, "big": true,
		"zoom_punch": 0.08,
	},
}

const ULT_DUR := 1.35
const ULT_IFRAMES := 1.22
const ULT_TICK_TIMES := [0.28, 0.40, 0.52, 0.64, 0.76]
const ULT_FINAL_TIME := 0.94
const ULT_RADIUS := 360.0

const COMBO_LIGHTS := ["atk1", "atk2", "atk3", "atk4"]

# ---- 敌人参数 ----
const ENEMIES := {
	"brute": {
		"title": "青岩傀", "hp": 110.0, "speed": 115.0, "patrol_speed": 50.0, "aggro": 540.0,
		"attack_range": 112.0, "attack_reach": 132.0, "attack_height": 130.0,
		"windup": 0.55, "active": 0.12, "recover": 0.55, "damage": 12.0, "kb": 360.0,
		"cooldown": 0.70, "poise": 0.0, "stagger": 0.0, "hitstun_scale": 1.0, "kb_scale": 1.0,
		"half_w": 52.0, "height": 150.0, "patrol_half": 150.0, "gold": 12.0, "zoom": 0.015,
	},
	"wisp": {
		"title": "灯符灵", "hp": 44.0, "speed": 85.0, "patrol_speed": 35.0, "aggro": 640.0,
		"attack_range": 430.0, "attack_reach": 0.0, "attack_height": 0.0,
		"windup": 0.50, "active": 0.05, "recover": 1.10, "damage": 8.0, "kb": 220.0,
		"cooldown": 0.90, "poise": 0.0, "stagger": 0.0, "hitstun_scale": 1.0, "kb_scale": 1.25,
		"half_w": 26.0, "height": 78.0, "patrol_half": 110.0, "hover": 132.0, "keep_dist": 250.0,
		"proj_speed": 330.0, "proj_radius": 13.0, "proj_life": 3.2, "gold": 8.0, "zoom": 0.0,
	},
	"elite": {
		"title": "玄岩傀", "hp": 230.0, "speed": 90.0, "patrol_speed": 40.0, "aggro": 620.0,
		"attack_range": 140.0, "attack_reach": 182.0, "attack_height": 165.0,
		"windup": 0.72, "active": 0.14, "recover": 0.70, "damage": 18.0, "kb": 440.0,
		"cooldown": 0.90, "poise": 70.0, "stagger": 0.90, "hitstun_scale": 0.55, "kb_scale": 0.5,
		"half_w": 64.0, "height": 196.0, "patrol_half": 130.0, "shock_radius": 170.0,
		"gold": 20.0, "zoom": 0.02,
	},
}

const ENEMY_DEATH_TIME := 0.85
const ENEMY_AIR_GRAVITY := 1900.0

# ---- 小工具 ----
static func zone_index_at(x: float) -> int:
	var i := 0
	for z in ZONES:
		if x >= float(z["x1"]):
			i += 1
	return clampi(i, 0, ZONES.size() - 1)

static func zone_name_at(x: float) -> String:
	return str(ZONES[zone_index_at(x)]["name"])

static func attack(key: String) -> Dictionary:
	return ATTACKS[key]

static func enemy_cfg(kind: String) -> Dictionary:
	return ENEMIES[kind]
