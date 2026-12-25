class_name GameUi
extends RefCounted
## Peças comuns às telas do jogo (menu, comparador, tutoriais).

const BACKGROUND := Color(0.07, 0.075, 0.1)
const MUTED := Color(0.7, 0.73, 0.8)
const SYMBOLS: Font = preload("res://assets/fontes/DejaVuSans.ttf")
const GREEN := Color(0.42, 0.75, 0.19)


## A última entrada foi do teclado: o foco posto pelo jogo aparece.
static var keyboard: bool = false


static func focus(control: Control) -> void:
	if control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus(not keyboard)


## Letra na escala escolhida; os símbolos que a fonte do Godot não tem vêm da DejaVu Sans.
static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = Settings.font(14)
	theme.default_font = font()
	# A caixa vazia do Godot some no fundo escuro.
	theme.set_icon("unchecked", "CheckBox", _box_icon(false))
	theme.set_icon("checked", "CheckBox", _box_icon(true))
	return theme


static func _box_icon(on: bool) -> Texture2D:
	var side := Settings.font(16)
	var img := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	img.fill(MUTED)
	img.fill_rect(Rect2i(2, 2, side - 4, side - 4), BACKGROUND)
	if on:
		img.fill_rect(Rect2i(5, 5, side - 10, side - 10), GREEN)
	return ImageTexture.create_from_image(img)


static func font() -> Font:
	var chain := FontVariation.new()
	chain.base_font = ThemeDB.fallback_font
	chain.fallbacks = [SYMBOLS]
	return chain


## Fundo, margens e coluna principal de uma tela.
static func page(parent: Control) -> VBoxContainer:
	parent.theme = make_theme()
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	parent.add_child(margin)
	# Com letras grandes, o que não cabe rola.
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	margin.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box


static func title(key: String, size: int) -> Label:
	var label := Label.new()
	label.text = TranslationServer.translate(key)
	label.add_theme_font_size_override("font_size", Settings.font(size))
	label.add_theme_color_override("font_color", GREEN)
	return label


static func text(content: String, size: int) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_size_override("font_size", Settings.font(size))
	label.add_theme_color_override("font_color", MUTED)
	return label


static func export_button(on_press: Callable) -> Button:
	var button := Button.new()
	button.text = TranslationServer.translate("EXPORT_BUTTON")
	button.tooltip_text = TranslationServer.translate("EXPORT_TIP")
	button.pressed.connect(on_press)
	return button


static func menu_button(on_press: Callable) -> Button:
	var button := Button.new()
	button.text = TranslationServer.translate("UI_MENU")
	button.tooltip_text = TranslationServer.translate("UI_MENU_TIP")
	button.pressed.connect(on_press)
	return button
