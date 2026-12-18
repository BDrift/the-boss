extends Node
## THE LOOK OF ALL MENUS (autoload "UiStyle").
## Dark fantasy, Hades-like: obsidian backgrounds, bone text, iron borders,
## blood-crimson for the main buttons and danger, tarnished gold for rare things,
## spectral teal ONLY for souls.
##
## Fonts: Cinzel (titles) and Fira Sans (body text, numbers with even widths).
## They are in res://fonts/ (free fonts, see the OFL files there).
## Every menu builds its parts with the helpers below, so one change here
## changes the whole game.

# ---------------------------------------------------------------- Palette (60 / 30 / 10)
const ABYSS := Color("#0c0a0e")
const ABYSS_2 := Color("#17121a")
const IRON := Color("#2b242d")
const IRON_LIGHT := Color("#4a3f4c")
const BONE := Color("#c9bfa9")
const BONE_BRIGHT := Color("#e6dec8")
const MUTED := Color("#7a6f64")
const BLOOD := Color("#9e1b24")
const BLOOD_BRIGHT := Color("#d23a3f")
const GOLD := Color("#d49b35")
const SOUL := Color("#49a69a")

const TITLE_FONT_PATH := "res://fonts/Cinzel.ttf"
const BODY_FONT_PATH := "res://fonts/FiraSans-Regular.ttf"
const BODY_BOLD_PATH := "res://fonts/FiraSans-SemiBold.ttf"

var title_font: Font
var title_bold: Font
var body_font: Font
var body_bold: Font
## Fira Sans with tabular numbers (counters never jitter).
var numbers_font: Font


func _init() -> void:
	var cinzel := _load_font(TITLE_FONT_PATH)
	title_font = _variation(cinzel, 500)
	title_bold = _variation(cinzel, 700)
	body_font = _load_font(BODY_FONT_PATH)
	body_bold = _load_font(BODY_BOLD_PATH)
	var tab := FontVariation.new()
	tab.base_font = body_bold
	tab.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	numbers_font = tab


func _ready() -> void:
	# Every Control in the game uses the project theme (scenes/ui/theme.tres):
	# give it the new fonts and the new look here.
	var theme := ThemeDB.get_project_theme()
	if theme == null:
		return
	theme.default_font = body_font
	theme.default_font_size = 17
	theme.set_color("font_color", "Label", BONE)
	theme.set_color("default_color", "RichTextLabel", BONE)
	theme.set_font("bold_font", "RichTextLabel", body_bold)
	theme.set_font("font", "Button", title_bold)
	theme.set_color("font_color", "Button", BONE)
	theme.set_color("font_hover_color", "Button", BONE_BRIGHT)
	theme.set_color("font_pressed_color", "Button", BONE_BRIGHT)
	theme.set_color("font_focus_color", "Button", BONE_BRIGHT)
	theme.set_color("font_disabled_color", "Button", MUTED.darkened(0.3))
	theme.set_stylebox("normal", "Button", button_box(IRON_LIGHT, ABYSS_2))
	theme.set_stylebox("hover", "Button", button_box(BLOOD_BRIGHT, Color("#241519")))
	theme.set_stylebox("focus", "Button", button_box(BLOOD_BRIGHT, Color("#241519")))
	theme.set_stylebox("pressed", "Button", button_box(GOLD, Color("#30161a")))
	theme.set_stylebox("disabled", "Button", button_box(IRON, ABYSS.lerp(ABYSS_2, 0.5)))
	theme.set_stylebox("panel", "PanelContainer", panel_box())
	theme.set_stylebox("background", "ProgressBar", bar_back())
	theme.set_stylebox("fill", "ProgressBar", bar_fill(BLOOD))
	theme.set_font("font", "ProgressBar", numbers_font)
	theme.set_stylebox("separator", "HSeparator", _separator())


# ---------------------------------------------------------------- Fonts

## Loads a .ttf straight from the file (works even before Godot has imported it).
static func _load_font(path: String) -> Font:
	if FileAccess.file_exists(path):
		var file := FontFile.new()
		if file.load_dynamic_font(path) == OK:
			return file
	if ResourceLoader.exists(path):
		return load(path)
	return ThemeDB.fallback_font


static func _variation(font: Font, weight: int) -> Font:
	var v := FontVariation.new()
	v.base_font = font
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	v.spacing_glyph = 1
	return v


# ---------------------------------------------------------------- Boxes

func button_box(border: Color, fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.border_width_bottom = 2
	box.set_corner_radius_all(2)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 4
	return box


## The main panel look: obsidian with an iron border and a faint inner glow.
func panel_box(border: Color = IRON_LIGHT, fill: Color = Color(ABYSS_2, 0.96)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.set_content_margin_all(18)
	box.shadow_color = Color(0, 0, 0, 0.55)
	box.shadow_size = 12
	return box


func bar_back() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(ABYSS, 0.9)
	box.border_color = IRON_LIGHT
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	return box


func bar_fill(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(2)
	box.border_color = color.lightened(0.25)
	box.border_width_top = 1
	return box


func _separator() -> StyleBoxLine:
	var line := StyleBoxLine.new()
	line.color = IRON_LIGHT
	line.thickness = 1
	return line


## A flat box with no look at all (for text-only buttons).
func empty_box() -> StyleBoxEmpty:
	var box := StyleBoxEmpty.new()
	return box


# ---------------------------------------------------------------- Labels

func title(text: String, size: int = 48, color: Color = BONE_BRIGHT, bold: bool = true) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", title_bold if bold else title_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.add_theme_constant_override("shadow_outline_size", 6)
	return label


func body(text: String, size: int = 17, color: Color = BONE, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", body_bold if bold else body_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func number(text: String, size: int = 20, color: Color = BONE_BRIGHT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", numbers_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func rich(size: int = 17) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.add_theme_font_override("normal_font", body_font)
	label.add_theme_font_override("bold_font", body_bold)
	label.add_theme_font_size_override("normal_font_size", size)
	label.add_theme_font_size_override("bold_font_size", size)
	label.add_theme_color_override("default_color", BONE)
	return label


## Small caps label above a section ("THE HERO REMEMBERS").
func overline(text: String, color: Color = MUTED) -> Label:
	var label := title(text.to_upper(), 15, color, false)
	label.add_theme_constant_override("shadow_outline_size", 0)
	return label


# ---------------------------------------------------------------- Buttons

## The big crimson button (DESCEND, ENTER THE ARENA...).
func cta_button(text: String, min_width: float = 280.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(min_width, 62)
	button.add_theme_font_override("font", title_bold)
	button.add_theme_font_size_override("font_size", 26)
	var normal := button_box(BLOOD_BRIGHT, BLOOD.darkened(0.15))
	normal.border_width_bottom = 3
	var hover := button_box(GOLD, BLOOD)
	hover.border_width_bottom = 3
	hover.shadow_color = Color(BLOOD_BRIGHT, 0.45)
	hover.shadow_size = 14
	var pressed := button_box(GOLD, BLOOD.darkened(0.35))
	var disabled := button_box(IRON, Color(ABYSS_2, 0.9))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", BONE_BRIGHT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.2))
	return button


## A quiet button with only an iron outline (Back, Reroll...).
func quiet_button(text: String, size: int = 18) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_override("font", title_bold)
	button.add_theme_font_size_override("font_size", size)
	return button


# ---------------------------------------------------------------- Small pieces

## A thin ornamental rule with a diamond in the middle.
func divider(width: float = 420.0, color: Color = IRON_LIGHT) -> Control:
	var c := Ornament.new()
	c.custom_minimum_size = Vector2(width, 14)
	c.color = color
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


class Ornament extends Control:
	var color: Color = Color.WHITE

	func _draw() -> void:
		var mid := size / 2.0
		draw_line(Vector2(0, mid.y), Vector2(mid.x - 10, mid.y), color, 1.0)
		draw_line(Vector2(mid.x + 10, mid.y), Vector2(size.x, mid.y), color, 1.0)
		var d := PackedVector2Array([mid + Vector2(0, -5), mid + Vector2(5, 0), mid + Vector2(0, 5), mid + Vector2(-5, 0)])
		draw_colored_polygon(d, color)


## A full-screen vignette (dark edges), drawn with a small shader.
func vignette(strength: float = 0.85) -> ColorRect:
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float strength = 0.85;
uniform vec4 tint : source_color = vec4(0.047, 0.039, 0.055, 1.0);
void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= 1.35;
	float d = length(uv);
	float v = smoothstep(0.32, 0.82, d) * strength;
	COLOR = vec4(tint.rgb, v);
}
"""
	mat.shader = shader
	mat.set_shader_parameter("strength", strength)
	rect.material = mat
	return rect


## Colour of a hero counter (or a fallback).
static func counter_color(counter: String) -> Color:
	if HeroCounters.INFO.has(counter):
		return HeroCounters.INFO[counter]["color"]
	return BONE
