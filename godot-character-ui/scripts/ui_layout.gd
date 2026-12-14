class_name UILayout
extends RefCounted

# Single source of truth for the 1280x720 layout.
#
# All numbers are normalised targets measured from local-only reference
# screenshots (NOT shipped): primary ref = 7723 guide frame 902x625 (full
# window incl. header + add-point popup); left-half elements that are hidden
# behind the popup in that frame come from the official 829x553 frame mapped
# through a panel-affine transform (see docs/fidelity-1to1.md).
#   x1280 = x_ref / 902 * 1280      y720 = y_ref / 625 * 720
# Round elements keep circular geometry (diameter = d_ref * 720/625); F1
# compares their centres only (anchor mode), see docs/fidelity-1to1.md §6.

const OUT := Vector2(1280, 720)

# name -> [x, y, w, h] in 1280x720 logical pixels
const RECTS := {
	"panel_frame": [19.9, 49.5, 1237.4, 662.4],
	"title": [181.6, 9.2, 204.3, 39.2],
	"left_tag": [0.0, 129.0, 62.4, 147.5],
	"rank_pill": [615.9, 91.0, 93.7, 47.2],
	"rank_value": [747.8, 103.7, 160.4, 25.3],
	"fame": [1071.4, 92.2, 154.7, 34.6],
	"exp_label": [607.4, 159.0, 56.8, 30.0],
	"exp_bar": [691.1, 161.3, 350.5, 21.9],
	"lvl_btn": [1067.1, 147.5, 97.9, 47.2],
	"vigor_label": [607.4, 210.8, 53.9, 25.3],
	"vigor_bar": [691.1, 214.3, 350.5, 21.9],
	"use_btn": [1067.1, 200.4, 97.9, 47.2],
	"reset_btn": [1008.1, 622.3, 187.5, 55.9],
	# left half (from the 829x553 frame, panel-affine mapped)
	"name_text": [181.7, 93.7, 117.6, 29.9],
	"level_text": [388.3, 88.5, 85.8, 31.2],
	"fashion_badge": [464.6, 184.6, 79.5, 85.7],
	"btn0": [219.8, 530.1, 44.5, 37.7],
	"btn1": [275.4, 530.1, 44.5, 37.7],
	"btn2": [331.1, 530.1, 44.5, 37.7],
	"clan_label": [95.9, 584.7, 79.5, 36.4],
	"clan_pill": [184.9, 580.8, 270.2, 39.0],
	"title_label": [95.9, 639.2, 79.5, 39.0],
	"title_pill": [184.9, 637.9, 257.5, 40.3],
	# add-point popup (primary frame)
	"popup": [48.2, 71.4, 546.3, 614.0],
	"popup_x": [596.0, 76.0, 49.7, 50.7],
	"popup_title": [255.4, 94.5, 124.9, 27.6],
	"tab_rec": [71.0, 138.2, 136.2, 38.0],
	"tab_oth": [71.0, 202.8, 136.2, 39.2],
	"tab_cus": [71.0, 268.4, 136.2, 39.2],
	"btn_cancel": [105.0, 608.3, 183.1, 55.3],
	"btn_confirm": [353.3, 608.3, 184.5, 55.3],
}

# name -> [center_x, center_y, diameter] (diameter scaled by the height ratio)
const CIRCLES := {
	"close": [1264.4, 55.3, 53.0],
	"red_emblem": [96.7, 108.6, 37.7],
	"pencil": [329.5, 108.0, 33.8],
	"bang": [526.5, 109.3, 36.4],
	"help_circle": [129.2, 543.1, 49.4],
	"emblem_circle": [453.4, 543.1, 57.2],
	"refresh": [464.6, 654.8, 36.4],
	"gift": [1202.0, 171.1, 43.8],
	"up_arrow": [1202.0, 572.5, 46.1],
	"pie1": [318.6, 197.6, 100.2],
	"pie2": [490.3, 197.6, 100.2],
	"pie3": [318.6, 385.3, 100.2],
}

const ROW_Y := [303.0, 357.1, 412.4, 466.6, 522.4, 576.0]
const ICON_X := 627.2
const ICON_D := 23.0
const L_LABEL_X := 649.9
const L_VALUE_X := 732.2
const R_LABEL_X := 984.8
const R_VALUE_X := 1046.4
const R_VALUE_W := 57.7
const LABEL_W := 56.8
const LABEL_H := 27.0
const VALUE_W := 170.0
const VALUE_H := 24.0

# Logical left/right split & inner panel (derived from panel_frame).
const PANEL_INNER := [35.0, 60.0, 1206.0, 642.0]
const SPLIT_X := 597.0
const DIVIDER_Y := 255.7

# Added interactive controls (not present in the reference -> marked magenta in
# F1 and excluded from the max-deviation figure). Positions are chosen in the
# empty bands of the reference layout so the 1:1 geometry stays untouched.
const ALLOC_PLUS_X := 1134.0
const ALLOC_MINUS_X := 1164.0
const ALLOC_ROW := [2, 3, 4, 5, 6]  # 体质/魔力/力量/耐力/敏捷 rows (1-based)
const SUB_LINE_POS := Vector2(181.7, 132.0)
const DETAIL_CARD := [606.0, 600.0, 390.0, 92.0]

# Add-point dialog: custom-ratio rows (inferred from the 819x544 reference
# popup layout mapped onto the unified popup card; not part of F1 targets).
const CUSTOM_ROW_Y := [238.0, 312.0, 386.0, 460.0, 534.0]
const CUSTOM_LABEL_X := 248.0
const CUSTOM_MINUS_X := 322.0
const CUSTOM_BOX := [352.0, 38.0, 116.0, 40.0]   # x, w, h relative to row centre y
const CUSTOM_PLUS_X := 494.0
const STEPPER_D := 42.0


static func rect(key: String) -> Rect2:
	var v: Array = RECTS[key]
	return Rect2(float(v[0]), float(v[1]), float(v[2]), float(v[3]))


static func snap(r: Rect2) -> Rect2:
	# integer-pixel placement: controls are laid out on whole pixels, F1 still
	# compares them against the un-snapped measured targets.
	return Rect2(round(r.position.x), round(r.position.y), round(r.size.x), round(r.size.y))


static func place(key: String) -> Rect2:
	return snap(rect(key))


static func place_circle(key: String) -> Rect2:
	return snap(circle_rect(key))


static func circle_rect(key: String) -> Rect2:
	var v: Array = CIRCLES[key]
	var d: float = float(v[2])
	return Rect2(float(v[0]) - d * 0.5, float(v[1]) - d * 0.5, d, d)


static func circle_center(key: String) -> Vector2:
	var v: Array = CIRCLES[key]
	return Vector2(float(v[0]), float(v[1]))


static func row_icon_rect(i: int) -> Rect2:
	var y: float = ROW_Y[i]
	return Rect2(ICON_X - ICON_D * 0.5, y - ICON_D * 0.5, ICON_D, ICON_D)


static func row_left_label_rect(i: int) -> Rect2:
	return Rect2(L_LABEL_X, ROW_Y[i] - 13.5, LABEL_W, LABEL_H)


static func row_left_value_rect(i: int) -> Rect2:
	return Rect2(L_VALUE_X, ROW_Y[i] - 12.0, VALUE_W, VALUE_H)


static func row_right_label_rect(i: int) -> Rect2:
	return Rect2(R_LABEL_X, ROW_Y[i] - 13.5, LABEL_W, LABEL_H)


static func row_right_value_rect(i: int) -> Rect2:
	return Rect2(R_VALUE_X, ROW_Y[i] - 12.0, R_VALUE_W, VALUE_H)
