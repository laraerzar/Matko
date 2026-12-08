extends RefCounted
## Pomožne funkcije za "igričarski" UI: menijske postavke, tipke, napisi.
## Uporaba: const UiKit := preload("res://Scripts/Polish/ui_kit.gd")

const ACCENT := Color("4cc9f0")
const WARM := Color("ffd166")
const TEXT_DIM := Color(0.78, 0.82, 0.95)
const FONT_NAMES := ["Nunito", "Fredoka", "Baloo 2", "Ubuntu", "Noto Sans", "Segoe UI"]


const MONO_FONTS := ["DejaVu Sans Mono", "Ubuntu Mono", "Liberation Mono", "Consolas", "monospace"]

# Predpomnilnik pisav: iskanje sistemske pisave je počasno, zato vsako
# kombinacijo ustvarimo samo enkrat in jo delimo med vsemi napisi.
static var _font_cache := {}
static var _base_fonts := {}


## Odebeljena pisava z razmikom med črkami (za naslove).
static func display_font(weight: int = 800, spacing: int = 4) -> Font:
	var key := "d_%d_%d" % [weight, spacing]
	if _font_cache.has(key):
		return _font_cache[key]
	var v := FontVariation.new()
	v.base_font = _system_font(FONT_NAMES, weight)
	v.spacing_glyph = spacing
	_font_cache[key] = v
	return v


## Pisava s fiksno širino (ure, številke letov).
static func mono_font(weight: int = 700) -> Font:
	return _system_font(MONO_FONTS, weight)


static func _system_font(names: Array, weight: int) -> SystemFont:
	var key := "%s_%d" % [names[0], weight]
	if _base_fonts.has(key):
		return _base_fonts[key]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	_base_fonts[key] = f
	return f


## Velik naslov (npr. "MATKO", "PAVZA").
static func title_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", display_font(900, maxi(2, size / 20)))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", WARM)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.28))
	l.add_theme_constant_override("outline_size", maxi(6, size / 7))
	l.add_theme_color_override("font_shadow_color", Color(ACCENT, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(3, size / 18))
	return l


## Manjši podnaslov z velikimi črkami.
static func caption_label(text: String, size: int = 18) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_override("font", display_font(700, 5))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(ACCENT, 0.9))
	return l


## Menijska postavka: brez okvirja, ob hoverju/fokusu zdrsne desno, pokaže se črtica.
static func menu_item(text: String, callback: Callable, font_size: int = 30) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(380, 0)
	b.set_meta("_no_juice", true)

	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 22
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, sb)

	b.add_theme_font_override("font", display_font(800, 1))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT_DIM)
	b.add_theme_color_override("font_hover_color", WARM)
	b.add_theme_color_override("font_focus_color", WARM)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))
	b.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.15, 0.8))
	b.add_theme_constant_override("outline_size", 4)

	var bar := ColorRect.new()
	bar.color = WARM
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	bar.offset_left = 0
	bar.offset_right = 5
	bar.offset_top = 12
	bar.offset_bottom = -12
	bar.scale = Vector2(1, 0)
	b.add_child(bar)

	b.mouse_entered.connect(func():
		if not b.disabled and not b.has_focus():
			b.grab_focus()
	)
	b.focus_entered.connect(func(): _highlight(b, sb, bar, true))
	b.focus_exited.connect(func(): _highlight(b, sb, bar, false))
	b.pressed.connect(callback)
	return b


static func _highlight(b: Button, sb: StyleBoxEmpty, bar: ColorRect, on: bool) -> void:
	if not b.is_inside_tree():
		return
	bar.pivot_offset = bar.size / 2.0
	var t := b.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(sb, "content_margin_left", 42.0 if on else 22.0, 0.18)
	t.tween_property(bar, "scale:y", 1.0 if on else 0.0, 0.18)
	if on:
		UiPolish.play_hover()


## "Tipka" za namige kontrol, npr. [WASD] premikanje
static func key_hint(key: String, action: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var cap := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.08)
	sb.border_color = Color(1, 1, 1, 0.3)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	cap.add_theme_stylebox_override("panel", sb)
	var key_label := Label.new()
	key_label.text = key
	key_label.add_theme_font_size_override("font_size", 13)
	cap.add_child(key_label)
	row.add_child(cap)

	var act := Label.new()
	act.text = action
	act.add_theme_font_size_override("font_size", 14)
	act.modulate = Color(1, 1, 1, 0.65)
	row.add_child(act)
	return row
