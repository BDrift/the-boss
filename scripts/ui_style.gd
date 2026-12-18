class_name UiStyle
## Shared look for the menus (main menu, Throne Room): colours, fonts and
## ready-made boxes, so every screen looks like it belongs to the same game.
## Change a colour here and all menus follow.

const GOLD := Color(0.96, 0.76, 0.42)
const BRONZE := Color(0.55, 0.38, 0.22)
const BRONZE_DARK := Color(0.28, 0.18, 0.11)
const PARCHMENT := Color(0.93, 0.87, 0.78)
const MUTED := Color(0.66, 0.6, 0.55)
const BLOOD := Color(0.78, 0.16, 0.08)
const INK := Color(0.035, 0.022, 0.026)

static var _fonts := {}


## Cinzel (the title font). "spacing" adds space between the letters,
## which makes small headings look classy ("BETWEEN RUNS").
static func title_font(weight: int = 700, spacing: int = 0) -> Font:
	var key := "title_%d_%d" % [weight, spacing]
	if not _fonts.has(key):
		var font := FontVariation.new()
		font.base_font = load("res://assets/ui/fonts/Cinzel.ttf")
		font.variation_opentype = {2003265652: weight}
		font.spacing_glyph = spacing
		_fonts[key] = font
	return _fonts[key]


## The body font (Alegreya Sans), optionally bold.
static func body_font(bold: bool = false) -> Font:
	var key := "body_%s" % bold
	if not _fonts.has(key):
		_fonts[key] = load("res://assets/ui/fonts/AlegreyaSans-%s.ttf" % ("Bold" if bold else "Medium"))
	return _fonts[key]


static func label(text: String, size: int, color: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	if font:
		l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A small heading with wide letters, e.g. "BETWEEN RUNS".
static func kicker(text: String, size: int = 15, color: Color = BRONZE) -> Label:
	return label(text.to_upper(), size, color.lightened(0.15), title_font(700, 4))


## A thin dark box with a 1-pixel bronze frame (the base of every panel and card).
static func frame(bg: Color = Color(0.05, 0.032, 0.036, 0.97), border: Color = BRONZE_DARK, margin: float = 18.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 6)
	s.anti_aliasing = true
	return s


## A decorative line: ——◆—— (fades out at both ends).
static func divider(width: float, color: Color = BRONZE) -> Control:
	var icon := UiIcon.new()
	icon.icon = "divider"
	icon.color = color
	icon.custom_minimum_size = Vector2(width, 14)
	return icon


## A clean button: dark, thin bronze frame, turns gold under the mouse.
## "primary" = the important one (red-gold).
static func style_button(button: Button, primary: bool = false, font_size: int = 18) -> void:
	var normal := frame(Color(0.42, 0.08, 0.04, 0.95) if primary else Color(0.07, 0.045, 0.045, 0.95),
		GOLD.darkened(0.25) if primary else BRONZE, 10.0)
	normal.shadow_size = 6
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.6, 0.13, 0.05, 1.0) if primary else Color(0.17, 0.07, 0.05, 1.0)
	hover.border_color = GOLD
	hover.shadow_color = Color(1.0, 0.45, 0.15, 0.35)
	hover.shadow_size = 14
	hover.shadow_offset = Vector2.ZERO
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = hover.bg_color.lightened(0.1)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.05, 0.045, 0.045, 0.85)
	disabled.border_color = Color(0.22, 0.19, 0.18)
	disabled.shadow_size = 0
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_font_override("font", title_font(700, 2))
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", GOLD if primary else PARCHMENT)
	button.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	button.add_theme_color_override("font_pressed_color", Color(1, 1, 0.9))
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.25))


## A full-screen gradient (for darkening one side of the screen or the edges).
## radial = dark edges (vignette); otherwise dark on the left, clear on the right.
static func shade(radial: bool, strength: float) -> TextureRect:
	var gradient := Gradient.new()
	var texture := GradientTexture2D.new()
	texture.width = 256
	texture.height = 256
	if radial:
		gradient.set_color(0, Color(0, 0, 0, 0))
		gradient.set_color(1, Color(0, 0, 0, strength))
		gradient.add_point(0.55, Color(0, 0, 0, 0))
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.15, 0.5)
	else:
		gradient.set_color(0, Color(0, 0, 0, strength))
		gradient.set_color(1, Color(0, 0, 0, 0))
		gradient.add_point(0.3, Color(0, 0, 0, strength * 0.8))
		texture.fill_from = Vector2(0, 0)
		texture.fill_to = Vector2(0.62, 0)
	texture.gradient = gradient
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
