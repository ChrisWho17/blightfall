extends RefCounted
class_name UIKit

const BG_DARK := Color(0.08, 0.08, 0.10, 0.94)
const PANEL_BG := Color(0.12, 0.12, 0.15, 0.95)
const BORDER := Color(0.36, 0.30, 0.26, 0.90)
const ACCENT := Color(0.88, 0.52, 0.20, 1.0)
const DANGER := Color(0.82, 0.18, 0.18, 1.0)
const SAFE := Color(0.24, 0.64, 0.44, 1.0)
const TEXT_MAIN := Color(0.95, 0.93, 0.89, 1.0)
const TEXT_MUTED := Color(0.70, 0.68, 0.64, 1.0)

static func style_panel(panel: PanelContainer, bg: Color = PANEL_BG, border: Color = BORDER, radius: int = 10) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)

static func make_button(text: String, bg: Color = Color(0.20, 0.20, 0.24, 0.95), min_size: Vector2 = Vector2(120, 44), font_size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT_MAIN)
	for st_name in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		var col := bg
		if st_name == "hover":
			col = bg.lightened(0.12)
		elif st_name == "pressed":
			col = bg.darkened(0.15)
		elif st_name == "disabled":
			col = bg.darkened(0.35)
			col.a = 0.6
		sb.bg_color = col
		sb.border_color = bg.lightened(0.28)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override(st_name, sb)
	return b

static func make_label(text: String, font_size: int = 16, col: Color = TEXT_MAIN) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l

static func fill_parent(c: Control) -> void:
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0
