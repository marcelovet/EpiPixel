class_name GameUi
extends RefCounted
## Peças comuns às telas do jogo (menu, comparador, tutoriais).

const BACKGROUND := Color(0.07, 0.075, 0.1)
const MUTED := Color(0.7, 0.73, 0.8)
const GREEN := Color(0.42, 0.75, 0.19)


## Fundo, margens e coluna principal de uma tela.
static func page(parent: Control) -> VBoxContainer:
	var theme := Theme.new()
	theme.default_font_size = 14
	parent.theme = theme
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	parent.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	return box


static func title(key: String, size: int) -> Label:
	var label := Label.new()
	label.text = TranslationServer.translate(key)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", GREEN)
	return label


static func text(content: String, size: int) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_size_override("font_size", size)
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
