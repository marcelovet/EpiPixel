class_name FocusRing
extends CanvasLayer
## Contorno em volta do controle em foco. O estilo padrão do Godot quase não aparece em vários
## controles (barras, mapa, gráfico). Com o mouse, o foco fica escondido, e o contorno também.

const COLOR := Color("#fbf236")
const MARGIN := 2.0

var _frame := Panel.new()


func _ready() -> void:
	layer = 10
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	_frame.add_theme_stylebox_override("panel", style)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.visible = false
	add_child(_frame)


func _process(_delta: float) -> void:
	var control := get_viewport().gui_get_focus_owner()
	_frame.visible = control != null and control.is_visible_in_tree() and control.has_focus(true)
	if _frame.visible:
		var box := control.get_global_rect().grow(MARGIN)
		_frame.position = box.position
		_frame.size = box.size
