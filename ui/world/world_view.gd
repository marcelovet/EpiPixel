class_name WorldView
extends Control
## Mapa do ABM: tiles de 16 px em escala 1× e um marcador por agente com a cor
## **e** a forma do compartimento (as mesmas do diagrama e do gráfico).
## Posições interpoladas entre passos (alpha), exceto na mistura homogênea.
## TODO(Fase 4): tiles e sprites definitivos em pixel art (cenário rural).

const TILE := 16
## Máscaras 5×5 das formas (contorno escuro de 1 px é acrescentado na textura).
const MASKS := {
	"circle": [".###.", "#####", "#####", "#####", ".###."],
	"triangle": ["..#..", ".###.", ".###.", "#####", "#####"],
	"square": ["#####", "#####", "#####", "#####", "#####"],
	"diamond": ["..#..", ".###.", "#####", ".###.", "..#.."],
	"cross": ["..#..", "..#..", "#####", "..#..", "..#.."],
	"hexagon": [".###.", "#####", "#.#.#", "#####", ".###."],
}
const GRASS := [Color("#4b692f"), Color("#52733a")]
const OUTLINE := Color(0.08, 0.08, 0.1)

var config: AbmConfig
var _sim: AbmSim
var _alpha: float = 1.0
var _textures: Array[ImageTexture] = []
var _offset := Vector2i(3, 3)


func _ready() -> void:
	clip_contents = true
	custom_minimum_size = Vector2(32 * TILE, 18 * TILE)


func setup(def: ModelDefinition, abm_config: AbmConfig) -> void:
	config = abm_config
	custom_minimum_size = Vector2(config.world_w * TILE, config.world_h * TILE)
	_textures.clear()
	for c in def.compartments:
		_textures.append(_marker(MASKS.get(c.shape, MASKS["circle"]), c.color))
	_sim = null
	queue_redraw()


func show_sim(sim: AbmSim, alpha: float) -> void:
	_sim = sim
	_alpha = clampf(alpha, 0.0, 1.0)
	queue_redraw()


static func _marker(mask: Array, color: Color) -> ImageTexture:
	var img := Image.create_empty(7, 7, false, Image.FORMAT_RGBA8)
	for y in 5:
		for x in 5:
			if mask[y][x] != "#":
				continue
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if img.get_pixel(x + 1 + dx, y + 1 + dy).a == 0.0:
						img.set_pixel(x + 1 + dx, y + 1 + dy, OUTLINE)
	for y in 5:
		for x in 5:
			if mask[y][x] == "#":
				img.set_pixel(x + 1, y + 1, color)
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	if config == null:
		return
	var cols := int(config.world_w)
	var rows := int(config.world_h)
	for y in rows:
		for x in cols:
			draw_rect(Rect2(x * TILE, y * TILE, TILE, TILE), GRASS[(x + y) % 2])
	# Escala do raio de contato no canto inferior esquerdo.
	var r_px := config.radius * TILE
	var center := Vector2(r_px + 4.0, rows * TILE - r_px - 4.0)
	draw_arc(center, r_px, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 1.0)
	draw_string(get_theme_default_font(), center + Vector2(-4, 4), "r", HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
		Color(1, 1, 1, 0.6))
	if _sim == null or _textures.is_empty():
		return
	var interpolate := config.movement != AbmConfig.Movement.WELL_MIXED
	for i in _sim.n:
		var x := _sim.px[i]
		var y := _sim.py[i]
		if interpolate:
			x = lerpf(_sim.prev_x[i], x, _alpha)
			y = lerpf(_sim.prev_y[i], y, _alpha)
		var pos := Vector2i(int(x * TILE), int(y * TILE)) - _offset
		draw_texture(_textures[_sim.comp[i]], pos)
