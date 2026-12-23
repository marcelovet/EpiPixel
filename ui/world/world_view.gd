class_name WorldView
extends Control
## Mapa do ABM: mundo ajustado a 512 × 288 px (16 px por tile no campo aberto), lugares
## com cor e letra, escurecimento à noite e um marcador por agente com a cor
## **e** a forma do compartimento (as mesmas do diagrama e do gráfico); a 2ª espécie
## em diante usa um tom mais escuro (`species_color`).
## Posições interpoladas entre passos (alpha), exceto na mistura homogênea.
## TODO(Fase 4): tiles e sprites definitivos em pixel art (cenário rural).

const VIEW := Vector2(512, 288)
## Cor de cada tipo de lugar (índice = WorldMap.Kind); a letra vem de "<nome>_LETTER".
const ZONE_COLORS := [Color("#d9a066"), Color("#847e87"), Color("#5b6ee1"), Color("#df7126"), Color("#8f974a"),
	Color("#8a6f30"), Color("#323c39")]
## Noite entre estas horas.
const NIGHT_START := 19.0
const NIGHT_END := 6.0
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
var _tile: float = 16.0


func _ready() -> void:
	clip_contents = true
	custom_minimum_size = VIEW


## Cor do compartimento na espécie g (g = 0: a própria; depois, mais escura).
static func species_color(color: Color, g: int) -> Color:
	return color if g == 0 else color.darkened(minf(0.6, 0.38 * g))


## Uma textura por slot (espécie × compartimento).
func setup(def: ModelDefinition, abm_config: AbmConfig, species: int = 1) -> void:
	config = abm_config
	_tile = minf(VIEW.x / config.world_w, VIEW.y / config.world_h)
	_textures.clear()
	for g in species:
		for c in def.compartments:
			_textures.append(_marker(MASKS.get(c.shape, MASKS["circle"]), species_color(c.color, g)))
	_sim = null
	queue_redraw()


func texture_count() -> int:
	return _textures.size()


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


static func is_night(time: float) -> bool:
	var hour := fposmod(time, 1.0) * 24.0
	return hour >= NIGHT_START or hour < NIGHT_END


func _draw_zones() -> void:
	var map := config.map
	if map == null:
		return
	var font := get_theme_default_font()
	for z in map.zone_count():
		var r := map.rect(z)
		var box := Rect2(r.position * _tile, r.size * _tile)
		var color: Color = ZONE_COLORS[map.kind[z]]
		draw_rect(box, Color(color, 0.55))
		draw_rect(box, color.darkened(0.4), false, 1.0)
		if box.size.x >= 9.0 and box.size.y >= 11.0:
			draw_string(font, box.position + Vector2(2, 10), tr(WorldMap.KIND_NAMES[map.kind[z]] + "_LETTER"),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.85))
	if _sim != null and is_night(_sim.t):
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.05, 0.07, 0.2, 0.4))


func _draw() -> void:
	if config == null:
		return
	var cols := int(config.world_w)
	var rows := int(config.world_h)
	for y in rows:
		for x in cols:
			draw_rect(Rect2(x * _tile, y * _tile, _tile, _tile), GRASS[(x + y) % 2])
	_draw_zones()
	# Escala do raio de contato no canto inferior esquerdo.
	var r_px := config.radius * _tile
	var center := Vector2(r_px + 4.0, rows * _tile - r_px - 4.0)
	draw_arc(center, r_px, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 1.0)
	draw_string(get_theme_default_font(), center + Vector2(-4, 4), "r", HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
		Color(1, 1, 1, 0.6))
	if _sim == null or _textures.is_empty():
		return
	if _textures.size() < _sim.rules.slots:
		return
	var interpolate: Array[bool] = []
	for mover in _sim.movers:
		interpolate.append(mover.interpolates())
	for i in _sim.n:
		if _sim.comp[i] >= _sim.rules.slots:
			continue  # retirado
		var x := _sim.px[i]
		var y := _sim.py[i]
		if interpolate[_sim.species[i]]:
			x = lerpf(_sim.prev_x[i], x, _alpha)
			y = lerpf(_sim.prev_y[i], y, _alpha)
		var pos := Vector2i(int(x * _tile), int(y * _tile)) - _offset
		draw_texture(_textures[_sim.comp[i]], pos)
