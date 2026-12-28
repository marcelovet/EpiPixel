class_name WorldView
extends Control
## Mapa do ABM em três níveis. Visão geral: 512 × 288 px, lugares em cor e letra e um
## marcador por agente. Ampliado: o mundo inteiro em 1024 × 576 px, com a pixel art.
## Aproximado: a mesma arte em dobro, com câmera. Em todos, o marcador tem a cor **e** a
## forma do compartimento (as mesmas do diagrama e do gráfico); cada espécie usa um tom
## próprio (`species_color`).
## Posições interpoladas entre passos (alpha), exceto na mistura homogênea.

signal agent_clicked(id: int)
signal level_requested(level: Level)

enum Level { OVERVIEW, ENLARGED, CLOSE }

const VIEW := Vector2(512, 288)
const LARGE_VIEW := Vector2(1024, 576)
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
	"x": ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
}
const MARKER := 7
const GRASS := [Color("#4b692f"), Color("#52733a")]
const OUTLINE := Color(0.08, 0.08, 0.1)
const SELECTED_COLOR := Color.WHITE
const CHAIN_COLOR := Color("#fbf236")
## Distância máxima do clique ao indivíduo (px).
const CLICK_REACH := 12.0
## Deslocamento por passo (tiles) a partir do qual o indivíduo anda.
const WALK_STEP := 0.02

var config: AbmConfig
var level: Level = Level.OVERVIEW
## Canto superior esquerdo do que se vê, em tiles.
var camera := Vector2.ZERO
var _sim: AbmSim
var _alpha: float = 1.0
## Textura única: arte e, abaixo dela, um marcador por slot.
var _atlas: Texture2D
var _markers: Array[Rect2] = []
## Por slot, a aparência; por agente, 1 = olha para a esquerda.
var _looks := PackedStringArray()
var _faces_left := PackedByteArray()
var _grass: Texture2D
var _ground: Texture2D
var _ground_key: String = "-"
var _tile: float = 16.0
var _selected: int = -1
var _chain := {}
var _drag_from := Vector2.INF
var _dragged: bool = false
## Por slot, 1 = compartimento de infectados.
var _infected := PackedByteArray()
## Indivíduo em que o teclado parou (id; −1 = nenhum).
var _focused: int = -1


func _ready() -> void:
	clip_contents = true
	custom_minimum_size = VIEW
	# Pixel nítido só aqui: o texto da interface precisa do filtro suave quando a janela não tem 720 px.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Cor do compartimento na espécie g: a própria, mais escura, mais clara, acinzentada.
static func species_color(color: Color, g: int) -> Color:
	match g:
		0:
			return color
		1:
			return color.darkened(0.38)
		2:
			return color.lightened(0.5)
	return color.lerp(Color(0.62, 0.62, 0.62), 0.6)


## Um marcador por slot (espécie × compartimento). `species_ids` vazio = uma espécie genérica.
func setup(def: ModelDefinition, abm_config: AbmConfig, species: int = 1, species_ids := PackedStringArray()) -> void:
	config = abm_config
	var art := WorldArt.atlas_image()
	var slots := species * def.compartments.size()
	var per_row := art.get_width() / MARKER
	var sheet := Image.create_empty(art.get_width(), art.get_height() + MARKER * ceili(float(slots) / per_row), false, Image.FORMAT_RGBA8)
	sheet.blit_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), Vector2i.ZERO)
	_markers.clear()
	_looks.clear()
	_infected.clear()
	_focused = -1
	for g in species:
		var look := WorldArt.look_for(species_ids[g] if g < species_ids.size() else "", config.profile(g))
		for c in def.compartments:
			var at := Vector2i(_markers.size() % per_row, _markers.size() / per_row) * MARKER + Vector2i(0, art.get_height())
			sheet.blit_rect(_marker(MASKS.get(c.shape, MASKS["circle"]), species_color(c.color, g)),
				Rect2i(0, 0, MARKER, MARKER), at)
			_markers.append(Rect2(at, Vector2(MARKER, MARKER)))
			_looks.append(look)
			_infected.append(int(c.infected))
	_atlas = ImageTexture.create_from_image(sheet)
	var key := "%s %s %s" % [config.map.id if config.map != null else "", config.world_w, config.world_h]
	if key != _ground_key:
		_ground_key = key
		_ground = null
		_grass = _bake_grass(int(config.world_w), int(config.world_h))
	_sim = null
	_faces_left.clear()
	select(-1)
	set_level(level)


func marker_count() -> int:
	return _markers.size()


func set_level(value: Level) -> void:
	level = value
	custom_minimum_size = VIEW if level == Level.OVERVIEW else LARGE_VIEW
	if config == null:
		return
	var area := custom_minimum_size
	_tile = minf(area.x / config.world_w, area.y / config.world_h) * (2.0 if level == Level.CLOSE else 1.0)
	if level != Level.OVERVIEW and _ground == null:
		_ground = ImageTexture.create_from_image(WorldArt.bake_ground(config.map, LARGE_VIEW, _large_tile()))
	move_camera(camera)


## Lado de um tile no mapa ampliado (px).
func _large_tile() -> float:
	return minf(LARGE_VIEW.x / config.world_w, LARGE_VIEW.y / config.world_h)


## Põe o canto da câmera em `corner` (tiles), sem sair do mundo.
func move_camera(corner: Vector2) -> void:
	var seen := custom_minimum_size / _tile
	camera = corner.clamp(Vector2.ZERO, (Vector2(config.world_w, config.world_h) - seen).max(Vector2.ZERO))
	queue_redraw()


func to_world(point: Vector2) -> Vector2:
	return point / _tile + camera


func to_view(point: Vector2) -> Vector2:
	return (point - camera) * _tile


## Destaca um indivíduo (id; −1 = ninguém) e a cadeia de infecção dele.
func select(id: int, chain := PackedInt32Array()) -> void:
	_selected = id
	_chain.clear()
	for other in chain:
		_chain[other] = true
	queue_redraw()


func show_sim(sim: AbmSim, alpha: float) -> void:
	_sim = sim
	_alpha = 1.0 if Settings.less_motion else clampf(alpha, 0.0, 1.0)
	queue_redraw()


## Id do indivíduo mais perto do ponto (px), até CLICK_REACH; −1 se não há.
func agent_at(point: Vector2) -> int:
	if _sim == null:
		return -1
	var best := -1
	var reach := CLICK_REACH
	for i in _sim.n:
		if _sim.comp[i] < _sim.rules.slots:
			var distance := to_view(_position(i)).distance_to(point)
			if distance < reach:
				reach = distance
				best = _sim.agent_id[i]
	return best


## Onde o indivíduo i é desenhado (tiles).
func _position(i: int) -> Vector2:
	var now := Vector2(_sim.px[i], _sim.py[i])
	if _sim.movers[_sim.species[i]].interpolates():
		return Vector2(_sim.prev_x[i], _sim.prev_y[i]).lerp(now, _alpha)
	return now


## Setas passam de um infectado a outro, na ordem dos números; Enter abre a ficha.
func _key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_RIGHT, KEY_DOWN:
			focus_infected(1)
		KEY_LEFT, KEY_UP:
			focus_infected(-1)
		KEY_ENTER, KEY_KP_ENTER:
			if _focused < 0:
				return
			agent_clicked.emit(_focused)
		_:
			return
	accept_event()


func focus_infected(direction: int) -> void:
	if _sim == null:
		return
	var best := -1
	var first := -1
	for i in _sim.n:
		var s := _sim.comp[i]
		if s >= _sim.rules.slots or _infected[s] == 0:
			continue
		var id := _sim.agent_id[i]
		if first < 0 or (id - first) * direction < 0:
			first = id
		if _focused >= 0 and (id - _focused) * direction > 0 and (best < 0 or (id - best) * direction < 0):
			best = id
	_focused = best if best >= 0 else first
	var at := CaseHistory.agent_of(_sim, _focused) if _focused >= 0 else -1
	if at >= 0:
		move_camera(_position(at) - custom_minimum_size / _tile / 2.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_key(event)
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_drag_from = button.position
			_dragged = false
		else:
			if not _dragged:
				agent_clicked.emit(agent_at(button.position))
			_drag_from = Vector2.INF
		accept_event()
	elif button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var next := clampi(level + (1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 0, Level.CLOSE)
		if next != level:
			var pointed := to_world(button.position)
			level_requested.emit(next as Level)
			move_camera(pointed - custom_minimum_size / _tile / 2.0)
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _drag_from != Vector2.INF:
		if _dragged or motion.position.distance_to(_drag_from) > 4.0:
			_dragged = true
			move_camera(camera - motion.relative / _tile)
		accept_event()


static func _marker(mask: Array, color: Color) -> Image:
	var img := Image.create_empty(MARKER, MARKER, false, Image.FORMAT_RGBA8)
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
	return img


## Um pixel por tile, em xadrez.
static func _bake_grass(cols: int, rows: int) -> Texture2D:
	var img := Image.create_empty(cols, rows, false, Image.FORMAT_RGBA8)
	for y in rows:
		for x in cols:
			img.set_pixel(x, y, GRASS[(x + y) % 2])
	return ImageTexture.create_from_image(img)


static func is_night(time: float) -> bool:
	var hour := fposmod(time, 1.0) * 24.0
	return hour >= NIGHT_START or hour < NIGHT_END


func _draw() -> void:
	if config == null:
		return
	var world := Rect2(-camera * _tile, Vector2(config.world_w, config.world_h) * _tile)
	if level == Level.OVERVIEW:
		draw_texture_rect(_grass, world, false)
		_draw_zones()
	else:
		draw_texture_rect(_ground, world, false)
	if config.map != null and _sim != null and is_night(_sim.t):
		draw_rect(world, Color(0.05, 0.07, 0.2, 0.4))
	_draw_radius()
	if _sim == null or _markers.size() < _sim.rules.slots:
		return
	if level == Level.OVERVIEW:
		_draw_markers()
	else:
		_draw_sprites()
	if _selected >= 0 or _focused >= 0:
		_draw_selection()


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


## Escala do raio de contato no canto inferior esquerdo.
func _draw_radius() -> void:
	var r_px := config.radius * _tile
	var center := Vector2(r_px + 4.0, custom_minimum_size.y - r_px - 4.0)
	draw_arc(center, r_px, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 1.0)
	draw_string(get_theme_default_font(), center + Vector2(-4, 4), "r", HORIZONTAL_ALIGNMENT_LEFT, -1, Settings.font(11),
		Color(1, 1, 1, 0.6))


func _interpolated() -> Array[bool]:
	var out: Array[bool] = []
	for mover in _sim.movers:
		out.append(mover.interpolates())
	return out


func _draw_markers() -> void:
	var interpolate := _interpolated()
	var slots := _sim.rules.slots
	var box := Vector2(MARKER, MARKER)
	for i in _sim.n:
		var s := _sim.comp[i]
		if s >= slots:
			continue  # retirado
		var x := _sim.px[i]
		var y := _sim.py[i]
		if interpolate[_sim.species[i]]:
			x = lerpf(_sim.prev_x[i], x, _alpha)
			y = lerpf(_sim.prev_y[i], y, _alpha)
		draw_texture_rect_region(_atlas, Rect2(Vector2(int(x * _tile) - 3, int(y * _tile) - 3), box), _markers[s])


## Os pés ficam na posição do indivíduo; o marcador, sobre a cabeça.
func _draw_sprites() -> void:
	var interpolate := _interpolated()
	var slots := _sim.rules.slots
	var scale_px := 2.0 if level == Level.CLOSE else 1.0
	var time := _sim.t - _sim.sub_dt * (1.0 - _alpha)
	if _faces_left.size() != _sim.n:
		_faces_left.resize(_sim.n)
	# Quadro de cada aparência e fase, para não refazer a conta por indivíduo.
	var phases := WorldArt.WALK_FRAMES
	var animated := not Settings.less_motion
	var frames := {}
	for look in _looks:
		if not frames.has(look):
			var table: Array[Rect2] = []
			for variant in WorldArt.LOOKS[look].size():
				for moving in 2:
					for phase in phases:
						table.append(WorldArt.frame_region(look, variant, WorldArt.frame_at(moving == 1, time, phase) if animated else 0))
			frames[look] = table
	var by_slot: Array = []
	for look in _looks:
		by_slot.append(frames[look])
	var alive := _sim.rules.alive
	var limit := custom_minimum_size + Vector2(32, 32)
	var marker_size := Vector2(MARKER, MARKER) * scale_px
	for i in _sim.n:
		var s := _sim.comp[i]
		if s >= slots:
			continue  # retirado
		var x := _sim.px[i]
		var y := _sim.py[i]
		var moving := 0
		if interpolate[_sim.species[i]]:
			var dx := x - _sim.prev_x[i]
			var dy := y - _sim.prev_y[i]
			if absf(dx) + absf(dy) > WALK_STEP:
				moving = 1
				if absf(dx) > WALK_STEP:
					_faces_left[i] = 1 if dx < 0.0 else 0
			x -= dx * (1.0 - _alpha)
			y -= dy * (1.0 - _alpha)
		var foot := Vector2(int((x - camera.x) * _tile), int((y - camera.y) * _tile))
		if foot.x < -32.0 or foot.y < -32.0 or foot.x > limit.x or foot.y > limit.y:
			continue
		var table: Array[Rect2] = by_slot[s]
		var id := _sim.agent_id[i]
		var region := table[((id % (table.size() / (2 * phases))) * 2 + moving) * phases + id / 3 % phases]
		var body := region.size * scale_px
		if alive[s] == 0:
			# Quem morreu da doença: só o marcador, no chão.
			draw_texture_rect_region(_atlas, Rect2(foot - marker_size.floor() * 0.5, marker_size), _markers[s])
			continue
		var top := foot - Vector2(body.x * 0.5, body.y)
		draw_texture_rect_region(_atlas, Rect2(top, Vector2(-body.x, body.y) if _faces_left[i] == 1 else body), region)
		draw_texture_rect_region(_atlas, Rect2(floorf(foot.x - marker_size.x * 0.5), top.y - marker_size.y + scale_px,
			marker_size.x, marker_size.y), _markers[s])


func _draw_selection() -> void:
	var lift := Vector2.ZERO if level == Level.OVERVIEW else Vector2(0, -4.0 if level == Level.ENLARGED else -8.0)
	var ring := 14.0 if level == Level.CLOSE else 7.0
	for i in _sim.n:
		var id := _sim.agent_id[i]
		if id == _focused and has_focus() and _sim.comp[i] < _sim.rules.slots:
			draw_arc(to_view(_position(i)) + lift, ring + 5.0, 0.0, TAU, 24, FocusRing.COLOR, 2.0)
		if _sim.comp[i] < _sim.rules.slots and (id == _selected or _chain.has(id)):
			draw_arc(to_view(_position(i)) + lift, ring + (2.0 if id == _selected else 0.0), 0.0, TAU, 20,
				SELECTED_COLOR if id == _selected else CHAIN_COLOR, 2.0 if id == _selected else 1.0)
