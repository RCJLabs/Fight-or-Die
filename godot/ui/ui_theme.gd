class_name UiTheme
extends RefCounted
## The look of src/ui/style.css as a Godot Theme: the same palette, light and
## dark, picked from the OS setting like the web version's color-scheme.
##
## Type variations (set Control.theme_type_variation):
##   Button: PrimaryButton, GhostButton, SmallButton, SegButton (toggle), NavButton
##   PanelContainer: Card, SoldCard, TopBar, Inset, Toast
##   Label: Display, H1, H2, H3, Muted, Small, SmallMuted, Tag, Stats, Note, Gold

const LIGHT := {
	"bg": Color("#f4f1ea"), "fg": Color("#1d1b18"), "muted": Color("#6b655c"), "card": Color("#fffdf8"),
	"line": Color("#d9d2c4"), "accent": Color("#9b2c1f"), "accent_fg": Color("#ffffff"),
	"win": Color("#2f6b3a"), "loss": Color("#9b2c1f"), "draw": Color("#7a6a2f"), "gold": Color("#8a6a12"),
	"card_hover": Color("#fbf6ec"), "side_a": Color("#8a3a2c"), "side_b": Color("#2f4f6b"),
}
const DARK := {
	"bg": Color("#151412"), "fg": Color("#ece7df"), "muted": Color("#a39b8f"), "card": Color("#1f1d1a"),
	"line": Color("#37332d"), "accent": Color("#d0533f"), "accent_fg": Color("#ffffff"),
	"win": Color("#6fbf7e"), "loss": Color("#e0705e"), "draw": Color("#d3bd6a"), "gold": Color("#e2bd52"),
	"card_hover": Color("#27241f"), "side_a": Color("#e3907a"), "side_b": Color("#86abd4"),
}
## Settings.colors "safe": over the palette, colors told apart without
## red-green (Okabe and Ito's): win blue, loss vermilion, draw grey; the
## fighters' sides orange and blue.
const SAFE_LIGHT := {
	"win": Color("#0a5f9e"), "loss": Color("#b34700"), "draw": Color("#666666"),
	"side_a": Color("#a85400"), "side_b": Color("#1f5f96"),
}
const SAFE_DARK := {
	"win": Color("#56b4e9"), "loss": Color("#f08a3c"), "draw": Color("#b0b0b0"),
	"side_a": Color("#f0a050"), "side_b": Color("#7cc0ef"),
}
## Placeholder art: one color per warrior token.
const WARRIOR_COLORS := {
	"samurai": Color("#a33a2a"), "knight": Color("#4a5a6e"), "viking": Color("#2f6b5a"),
	"roman": Color("#8a2f5a"), "spartan": Color("#a8741a"), "aztec": Color("#2a6e8a"),
	"mongol": Color("#6b5a2a"), "zulu": Color("#3d3a36"), "celt": Color("#3f7a3a"), "janissary": Color("#5a3a8a"),
	"rajput": Color("#d0661f"), "ming": Color("#2b4b8f"), "egyptian": Color("#b8963a"), "persian": Color("#1a8a8a"),
	"mamluk": Color("#d8a828"), "landsknecht": Color("#c8406e"), "gladiator": Color("#7a7a30"), "hussite": Color("#6a4a3a"),
	"maori": Color("#1f9a6a"), "comanche": Color("#9a5a2a"), "inca": Color("#e05a3a"), "apache": Color("#6a7a8a"),
	"varangian": Color("#5a2a6a"), "shaolin": Color("#e08a20"), "conquistador": Color("#7a1a1a"), "moro": Color("#3a9a3a"),
	"ethiopian": Color("#7a8a1a"), "joseon": Color("#3f86c0"), "agojie": Color("#2a4ab0"), "akali": Color("#26248a"),
	"tlingit": Color("#3aa098"), "hawaiian": Color("#d02a2a"), "highlander": Color("#24404a"), "haudenosaunee": Color("#9a3a8a"),
}
const BAR_A := Color("#8a3a2c")
const BAR_B := Color("#2f4f6b")
const BAR_DRAW := Color("#777777")
const BLOOD := Color("#b8352a")
const STAMINA := Color("#c9a227")

## Headings (Display, H1, H2) and the top bar's name: Alegreya SC Bold,
## under the SIL Open Font License (ui/fonts/OFL.txt). Body text keeps
## Godot's default.
const HEADING_FONT := preload("res://ui/fonts/AlegreyaSC-Bold.ttf")
## For characters the game's fonts lack (arrows, stars, ▲▼, ✓, Ṭ, ǎ, ʻ…):
## desktop and Android fall back on system fonts, but a browser gives Godot
## none, so they'd be boxes. DejaVu Sans 2.37, free license
## (ui/fonts/DejaVu-LICENSE.txt).
const SYMBOL_FONT := preload("res://ui/fonts/DejaVuSans.ttf")
## Cards let a little of the page's parchment through (paper_material).
const CARD_ALPHA := 0.8

## The palette in use. Set by build().
static var P: Dictionary = LIGHT
## Phone-sized layout (see Main.compact): smaller headings, tighter cards,
## taller touch targets. Set by build().
static var COMPACT := false


## Height of a dialog's title bar (Window title_height), which its frame
## takes in.
const DIALOG_TITLE_H := 34


static func box(bg: Color, border: Color = Color.TRANSPARENT, radius := 8, border_w := 1, mx := 12, my := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w if border.a > 0 else 0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	return sb


## Adds SYMBOL_FONT behind the body and heading fonts, once.
static func _add_fallbacks() -> void:
	for f: Font in [ThemeDB.fallback_font, HEADING_FONT]:
		if not f.fallbacks.has(SYMBOL_FONT):
			var fb := f.fallbacks.duplicate()
			fb.append(SYMBOL_FONT)
			f.fallbacks = fb


static func build(dark: bool, compact := false) -> Theme:
	_add_fallbacks()
	P = DARK if dark else LIGHT
	if Settings.safe_colors():
		P = P.duplicate()
		P.merge(SAFE_DARK if dark else SAFE_LIGHT, true)
	COMPACT = compact
	var t := Theme.new()
	t.default_font_size = 15
	# Rich text's bold: the default emboldens by 1.2, which at 15–17 px fills
	# the gap under a macron, so "ū" (Furūsiyya, Bāzūband) reads as "0".
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7
	t.set_font("bold_font", "RichTextLabel", bold)

	# Text
	for type in ["Label", "RichTextLabel"]:
		t.set_color("font_color" if type == "Label" else "default_color", type, P["fg"])
	t.set_color("font_color", "LineEdit", P["fg"])
	var labels := {
		"Display": [32 if compact else 44, "fg"], "H1": [23 if compact else 30, "fg"], "H2": [18 if compact else 21, "fg"], "H3": [16, "fg"], "Muted": [15, "muted"], "Small": [13, "fg"],
		"SmallMuted": [13, "muted"], "Tag": [12, "muted"], "Stats": [12, "muted"], "Note": [13, "muted"], "Gold": [15, "gold"],
	}
	for v in labels:
		t.set_type_variation(v, "Label")
		t.set_font_size("font_size", v, labels[v][0])
		t.set_color("font_color", v, P[labels[v][1]])
	for v in ["Display", "H1", "H2"]:
		t.set_font("font", v, HEADING_FONT)

	# Buttons (OptionButton and MenuButton inherit these)
	var normal := box(P["card"], P["line"])
	var hover := box(P["card"], P["fg"])
	var pressed := box(P["line"], P["fg"])
	var disabled := box(P["card"], P["line"])
	# A ring a controller's focus (Pad) can be seen by from a sofa.
	var focus := box(Color.TRANSPARENT, P["accent"], 9, 3)
	focus.draw_center = false
	focus.set_expand_margin_all(3)
	for state in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled], ["focus", focus], ["hover_pressed", pressed]]:
		t.set_stylebox(state[0], "Button", state[1])
	t.set_color("font_color", "Button", P["fg"])
	t.set_color("font_hover_color", "Button", P["fg"])
	t.set_color("font_pressed_color", "Button", P["fg"])
	t.set_color("font_focus_color", "Button", P["fg"])
	t.set_color("font_hover_pressed_color", "Button", P["fg"])
	var dim: Color = P["muted"]
	dim.a = 0.6
	t.set_color("font_disabled_color", "Button", dim)
	t.set_constant("h_separation", "Button", 6)

	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", box(P["accent"], P["accent"]))
	t.set_stylebox("hover", "PrimaryButton", box(P["accent"].lightened(0.12), P["accent"]))
	t.set_stylebox("pressed", "PrimaryButton", box(P["accent"].darkened(0.15), P["accent"]))
	t.set_stylebox("disabled", "PrimaryButton", box(P["accent"].darkened(0.3), P["accent"].darkened(0.3)))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "PrimaryButton", P["accent_fg"])

	t.set_type_variation("GhostButton", "Button")
	t.set_stylebox("normal", "GhostButton", box(Color.TRANSPARENT, P["line"]))

	t.set_type_variation("SegButton", "Button")
	t.set_font_size("font_size", "SegButton", 14)
	var seg_on := box(P["accent"], P["accent"], 8, 1, 12, 6)
	for state in [["normal", box(P["card"], P["line"], 8, 1, 12, 6)], ["hover", box(P["card_hover"], P["muted"], 8, 1, 12, 6)],
			["pressed", seg_on], ["hover_pressed", seg_on], ["disabled", box(P["card"], P["line"], 8, 1, 12, 6)]]:
		t.set_stylebox(state[0], "SegButton", state[1])
	for c in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "SegButton", P["accent_fg"])

	t.set_type_variation("NavButton", "Button")
	t.set_stylebox("normal", "NavButton", box(Color.TRANSPARENT, Color.TRANSPARENT, 8, 0, 12, 6))
	t.set_stylebox("hover", "NavButton", box(P["card_hover"], Color.TRANSPARENT, 8, 0, 12, 6))
	t.set_stylebox("pressed", "NavButton", box(P["line"], Color.TRANSPARENT, 8, 0, 12, 6))
	t.set_stylebox("disabled", "NavButton", box(P["line"], Color.TRANSPARENT, 8, 0, 12, 6))
	t.set_color("font_disabled_color", "NavButton", P["fg"])

	t.set_type_variation("SmallButton", "Button")
	t.set_font_size("font_size", "SmallButton", 13)
	for state in [["normal", box(P["card"], P["line"], 8, 1, 10, 4)], ["hover", box(P["card"], P["fg"], 8, 1, 10, 4)],
			["pressed", box(P["line"], P["fg"], 8, 1, 10, 4)], ["disabled", box(P["card"], P["line"], 8, 1, 10, 4)]]:
		t.set_stylebox(state[0], "SmallButton", state[1])

	# Popups (OptionButton lists, dialogs)
	t.set_stylebox("panel", "PopupMenu", box(P["card"], P["line"], 6, 1, 6, 6))
	t.set_color("font_color", "PopupMenu", P["fg"])
	t.set_color("font_hover_color", "PopupMenu", P["fg"])
	t.set_stylebox("hover", "PopupMenu", box(P["line"], Color.TRANSPARENT, 4, 0, 6, 2))
	# A dialog: a rounded frame round a square content panel (a window's
	# own dark background showed at rounded corners). The frame takes in the
	# title bar above the content: without it the title was drawn on
	# whatever lay behind, the top bar on a phone.
	var dialog_panel := box(P["bg"], P["line"], 0, 1, 16, 12)
	# Past the window's edge a little, so a row of pixels left over by
	# scaling doesn't show the window's dark background.
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_BOTTOM]:
		dialog_panel.set_expand_margin(side, 2)
	t.set_stylebox("panel", "AcceptDialog", dialog_panel)
	var frame := box(P["card"], P["line"], 10, 1, 16, 32)
	frame.expand_margin_top = DIALOG_TITLE_H
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_expand_margin(side, 5)
	t.set_stylebox("embedded_border", "Window", frame)
	t.set_stylebox("embedded_unfocused_border", "Window", frame)
	t.set_constant("title_height", "Window", DIALOG_TITLE_H)
	t.set_color("title_color", "Window", P["fg"])

	# Panels
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", box(card_bg(), P["line"], 10, 1, 10 if compact else 12, 9 if compact else 12))
	t.set_type_variation("SoldCard", "PanelContainer")
	var sold := box(Color.TRANSPARENT, P["line"], 10, 1, 12, 12)
	t.set_stylebox("panel", "SoldCard", sold)
	t.set_type_variation("TopBar", "PanelContainer")
	var bar := box(P["card"], Color.TRANSPARENT, 0, 0, 10 if compact else 16, 4 if compact else 8)
	bar.border_color = P["line"]
	bar.border_width_bottom = 1
	t.set_stylebox("panel", "TopBar", bar)
	t.set_type_variation("Inset", "PanelContainer")
	t.set_stylebox("panel", "Inset", box(P["bg"], P["line"], 8, 1, 10, 8))
	t.set_type_variation("Toast", "PanelContainer")
	t.set_stylebox("panel", "Toast", box(P["fg"], Color.TRANSPARENT, 10, 0, 18, 10))

	# Tooltips
	t.set_stylebox("panel", "TooltipPanel", box(P["card"], P["line"], 6, 1, 10, 6))
	t.set_color("font_color", "TooltipLabel", P["fg"])
	t.set_font_size("font_size", "TooltipLabel", 13)

	# Bars
	t.set_stylebox("background", "ProgressBar", box(P["line"], Color.TRANSPARENT, 6, 0, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(P["accent"], Color.TRANSPARENT, 6, 0, 0, 0))
	t.set_color("font_color", "ProgressBar", Color.WHITE)

	# Scrolling
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t


## A card's fill: the card color, letting the parchment show faintly.
static func card_bg() -> Color:
	return Color(P["card"], CARD_ALPHA)


## The page: parchment in the light palette (fine grain, fibers, faint
## blotches, warmer edges), a leather grain in the dark one. A shader on
## the page's background, so text and the fight stage stay clean.
static func paper_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = _PAPER_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var dark := P == DARK
	m.set_shader_parameter("base", P["bg"])
	m.set_shader_parameter("ink", Color("#6b4a26") if not dark else Color("#7a5a3a"))
	m.set_shader_parameter("edge", Color("#8a6a40") if not dark else Color("#000000"))
	m.set_shader_parameter("grain", 0.05 if not dark else 0.045)
	m.set_shader_parameter("blotch", 0.06 if not dark else 0.05)
	m.set_shader_parameter("vignette", 0.16 if not dark else 0.35)
	return m


const _PAPER_SHADER := """shader_type canvas_item;
uniform vec4 base : source_color;
uniform vec4 ink : source_color;
uniform vec4 edge : source_color;
uniform float grain = 0.05;
uniform float blotch = 0.06;
uniform float vignette = 0.16;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 px = FRAGCOORD.xy;
	float fine = hash(floor(px * 0.75));
	float fiber = vnoise(px * vec2(0.05, 0.45)) * 0.6 + vnoise(px * vec2(0.45, 0.05)) * 0.4;
	float cloud = vnoise(px * 0.0035) * 0.6 + vnoise(px * 0.012) * 0.4;
	float a = grain * (fine - 0.5) + grain * 1.2 * (fiber - 0.5) + blotch * (cloud - 0.5) * 2.0;
	vec3 c = base.rgb + (ink.rgb - base.rgb) * a;
	vec2 uv = (SCREEN_UV - 0.5) * vec2(1.0, 1.25);
	float v = smoothstep(0.3, 0.9, length(uv));
	c = mix(c, edge.rgb, vignette * v);
	COLOR = vec4(c, 1.0);
}
"""
