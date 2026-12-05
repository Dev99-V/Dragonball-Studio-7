class_name ArenaTheme
extends RefCounted
## Shared Godot Theme for ArenaSandbox UI (`[PIPE-UI]` Parchment & Timber concept — `image copy 11.png`):
## - Torn cream parchment panels (#F2E2CC), nailed wood timber bars (#6B4A35),
##   bold dark-brown ink contours (#332119), warm cream/ink typography, and tactile button feedback.
## - Prepared for "Spiegel" font (res://assets/fonts/Spiegel.ttf when provided).

const RpgUiKitScript = preload("res://scenes/runtime/RpgUiKit.gd")

const SPIEGEL_FONT_CANDIDATES := [
	"res://assets/fonts/Spiegel.ttf",
	"res://assets/fonts/Spiegel.otf",
	"res://assets/fonts/Spiegel-Regular.ttf",
	"res://assets/fonts/Spiegel_TT_Regular.ttf",
]


static func load_spiegel_font() -> Font:
	for p in SPIEGEL_FONT_CANDIDATES:
		if ResourceLoader.exists(p):
			var loaded := ResourceLoader.load(p)
			if loaded is Font:
				return loaded
	return null


static func make_frosted_style(bg_alpha: float = 0.94, border_color: Color = Color(0.20, 0.13, 0.10, 1.0), radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.29, 0.19, 0.13, bg_alpha)
	sb.border_color = border_color
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.08, 0.04, 0.02, 0.42)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


static func build_theme() -> Theme:
	var theme := Theme.new()
	var font := load_spiegel_font()
	if font != null:
		theme.default_font = font
	theme.default_font_size = 20

	var ink_col := RpgUiKitScript.COL_INK
	for cls in ["Label", "Button", "OptionButton"]:
		theme.set_font_size("font_size", cls, 19)
		theme.set_color("font_color", cls, RpgUiKitScript.COL_TEXT_CREAM)
		theme.set_color("font_hover_color", cls, Color(1.0, 0.99, 0.92, 1.0))
		theme.set_color("font_pressed_color", cls, RpgUiKitScript.COL_GOLD_BRIGHT)
		theme.set_color("font_outline_color", cls, ink_col)
		theme.set_constant("outline_size", cls, 3)
		theme.set_color("font_shadow_color", cls, Color(0.10, 0.05, 0.02, 0.72))
		theme.set_constant("shadow_offset_x", cls, 1)
		theme.set_constant("shadow_offset_y", cls, 1)

	var styles: Dictionary = RpgUiKitScript.make_button_style_set("wood", 14, 7, 7)
	for cls in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", cls, styles["normal"])
		theme.set_stylebox("hover", cls, styles["hover"])
		theme.set_stylebox("pressed", cls, styles["pressed"])
		theme.set_stylebox("disabled", cls, styles["disabled"])
		theme.set_color("font_disabled_color", cls, Color(0.68, 0.62, 0.56, 0.68))

	theme.set_stylebox("panel", "PanelContainer", RpgUiKitScript.make_parchment_panel_style(18, 16))
	return theme
