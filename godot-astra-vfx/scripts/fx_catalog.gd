extends RefCounted

# Data table for the 17 lab entries, in the order they appear in the reference
# showreel (BV17kyPzKETN). Names are descriptive labels written for this lab;
# all shapes/colours are original procedural interpretations.

const EFFECTS := [
	{
		"id": "holy_pillars", "name": "圣裁·六曜天柱", "family": "圣裁",
		"desc": "六道金辉天柱自天而降，蜂窝光壁与星屑环绕，落地绽放金色星芒。",
		"dur": 3.4, "floor": true, "accent": Color(1.0, 0.82, 0.34), "peak": 0.45, "shake": 0.35,
	},
	{
		"id": "fire_domes", "name": "炎爆·连珠火穹", "family": "炎爆",
		"desc": "四枚熔岩火穹依次撑开，岩浆翻涌、火环扩散，余烬四散。",
		"dur": 3.2, "floor": true, "accent": Color(1.0, 0.54, 0.16), "peak": 0.55, "shake": 0.55,
	},
	{
		"id": "void_beams", "name": "虚蚀·六门贯光", "family": "虚蚀",
		"desc": "天穹六门紫涡蓄能，向下贯射光束，地面裂出紫色雷纹。",
		"dur": 3.4, "floor": true, "accent": Color(0.71, 0.42, 1.0), "peak": 0.6, "shake": 0.25,
	},
	{
		"id": "red_pillars", "name": "赤裁·绯红天柱", "family": "赤裁",
		"desc": "五道绯红天柱轰然落地，白炽光芯、赤色光环与放射尖刺。",
		"dur": 3.4, "floor": true, "accent": Color(1.0, 0.25, 0.25), "peak": 0.5, "shake": 0.5,
	},
	{
		"id": "crescent_arcs", "name": "弧焰·十二式同屏", "family": "弧焰",
		"desc": "十二色弧月火刃同屏展开，焰舌翻卷、明灭各异。",
		"dur": 2.6, "floor": false, "accent": Color(1.0, 0.44, 0.71), "peak": 0.62, "shake": 0.15,
	},
	{
		"id": "star_fall", "name": "星坠·七色同屏", "family": "星坠",
		"desc": "七色流星坠向网格地面，落点光环、短光柱与星屑齐绽。",
		"dur": 3.0, "floor": true, "accent": Color(0.56, 0.85, 1.0), "peak": 0.52, "shake": 0.3,
	},
	{
		"id": "fire_ice", "name": "冰火双陨·双系同屏", "family": "冰火双陨",
		"desc": "炎陨与冰陨同屏坠地：烈火羽焰对冰晶雪华，一暖一冷。",
		"dur": 2.8, "floor": false, "accent": Color(1.0, 0.6, 0.24), "peak": 0.55, "shake": 0.35,
	},
	{
		"id": "tide_swirl", "name": "潮堇双陨·双系同屏", "family": "潮堇双陨",
		"desc": "蓝潮与堇绿双陨落地，化作旋涡水潭与酸池，光纹上浮。",
		"dur": 3.2, "floor": false, "accent": Color(0.4, 0.79, 1.0), "peak": 0.72, "shake": 0.25,
	},
	{
		"id": "star_quake", "name": "星核震落·双点错时", "family": "星核震落",
		"desc": "两枚暗核星体错时落地：金橙裂纹震爆，随后蓝色冲击环扩散。",
		"dur": 3.2, "floor": false, "accent": Color(0.94, 0.63, 0.38), "peak": 0.46, "shake": 0.5,
	},
	{
		"id": "thunder_dual", "name": "雷蚀双陨·双系同屏", "family": "雷蚀双陨",
		"desc": "金雷与紫雷双陨坠地，金色辐轮法阵与紫色三重环柱遥相呼应。",
		"dur": 3.4, "floor": false, "accent": Color(1.0, 0.82, 0.29), "peak": 0.72, "shake": 0.45,
	},
	{
		"id": "element_arrows", "name": "元素箭雨·炎霜同屏", "family": "元素箭雨",
		"desc": "炎箭与霜箭分落左右：焦土余烬与冰蓝符文圆环同屏。",
		"dur": 3.2, "floor": false, "accent": Color(1.0, 0.65, 0.29), "peak": 0.78, "shake": 0.25,
	},
	{
		"id": "eclipse_missile", "name": "星蚀飞弹·黑核雷涡", "family": "星蚀飞弹",
		"desc": "黑核雷涡飞弹拖着彩环射向石墙，命中炸出环涡星火。",
		"dur": 3.2, "floor": true, "accent": Color(0.88, 0.42, 1.0), "peak": 0.42, "shake": 0.3,
	},
	{
		"id": "gold_five", "name": "金砂·五旋风阵", "family": "金砂",
		"desc": "五道金色砂暴旋风环列身周，砂带翻卷、金屑升腾。",
		"dur": 3.2, "floor": true, "accent": Color(0.91, 0.76, 0.48), "peak": 0.55, "shake": 0.15,
	},
	{
		"id": "gold_abc", "name": "金砂·ABC 三版同屏", "family": "金砂",
		"desc": "三版金砂旋风同屏：A 金沙流岚 / B 黄金风暴 / C 圣辉风域。",
		"dur": 3.2, "floor": true, "accent": Color(0.95, 0.84, 0.58), "peak": 0.55, "shake": 0.15,
	},
	{
		"id": "five_shields", "name": "星幕·五盾同屏", "family": "星幕",
		"desc": "五名行者各顶一色星幕护盾：绯红、鎏金、靛蓝、紫电、银白。",
		"dur": 3.4, "floor": true, "accent": Color(0.54, 0.71, 1.0), "peak": 0.55, "shake": 0.15,
	},
	{
		"id": "molten_body", "name": "三相·熔火燃身", "family": "三相",
		"desc": "战士周身熔火燃身：铁甲化作赤金熔岩，火舌与火星升腾。",
		"dur": 3.4, "floor": false, "accent": Color(1.0, 0.42, 0.1), "peak": 0.5, "shake": 0.25,
	},
	{
		"id": "burn_quake", "name": "焚震·裂地火浪", "family": "焚震",
		"desc": "以身为心炸裂大地：黑烟、赤红火浪与碎石呈环状飞散。",
		"dur": 2.8, "floor": false, "accent": Color(1.0, 0.23, 0.16), "peak": 0.35, "shake": 0.8,
	},
]

const PARAM_KEYS := ["intensity", "speed", "life", "amount", "size", "hue", "trail", "shake"]
const PARAM_INFO := {
	"intensity": {"label": "强度", "min": 0.3, "max": 2.0, "def": 1.0},
	"speed": {"label": "速度", "min": 0.3, "max": 2.0, "def": 1.0},
	"life": {"label": "寿命", "min": 0.5, "max": 2.0, "def": 1.0},
	"amount": {"label": "数量", "min": 0.2, "max": 2.0, "def": 1.0},
	"size": {"label": "尺寸", "min": 0.5, "max": 2.0, "def": 1.0},
	"hue": {"label": "色调", "min": 0.0, "max": 1.0, "def": 0.5},
	"trail": {"label": "拖尾", "min": 0.0, "max": 1.0, "def": 0.5},
	"shake": {"label": "震屏", "min": 0.0, "max": 1.0, "def": 0.5},
}


static func count() -> int:
	return EFFECTS.size()


static func get_effect(index: int) -> Dictionary:
	return EFFECTS[posmod(index, EFFECTS.size())]


static func default_params() -> Dictionary:
	var p := {}
	for k: String in PARAM_KEYS:
		p[k] = float(PARAM_INFO[k]["def"])
	return p


static func clamp_param(key: String, value: float) -> float:
	var info: Dictionary = PARAM_INFO[key]
	return clampf(value, float(info["min"]), float(info["max"]))
