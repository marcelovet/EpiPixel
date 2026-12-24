class_name WorldArt
extends RefCounted
## Arte do mundo (assets/mundo.png, 128×128, paleta DB32): onde fica cada desenho no atlas,
## qual quadro cada indivíduo mostra e a pintura do chão com os lugares. Só desenho: nada
## aqui é lido pela simulação.

const TILE := 16
const FRAMES := 6
## Quadros 0–1: parado; 2–5: andando.
const IDLE_FRAMES := 2
const WALK_FRAMES := 4
## Quadros de caminhada e de repouso por dia simulado.
const WALK_RATE := 1.6
const IDLE_RATE := 0.3

## Por aparência: quadro 0 de cada variante (todas olham para a direita).
const LOOKS := {
	"human": [Rect2i(0, 0, 8, 8), Rect2i(48, 0, 8, 8), Rect2i(0, 8, 8, 8)],
	"dog": [Rect2i(48, 8, 8, 8)],
	"wildlife": [Rect2i(0, 16, 8, 8)],
	"cattle": [Rect2i(0, 24, 16, 16)],
}
## Molduras 24×24 em nove partes de 8 px.
const PLACES := {
	"home": Rect2i(0, 40, 24, 24), "work": Rect2i(24, 40, 24, 24), "school": Rect2i(48, 40, 24, 24),
	"market": Rect2i(72, 40, 24, 24), "clinic": Rect2i(96, 40, 24, 24), "pasture": Rect2i(0, 64, 24, 24),
	"pen": Rect2i(24, 64, 24, 24), "refuge": Rect2i(48, 64, 24, 24), "barn": Rect2i(72, 64, 24, 24),
}
## Móveis que preenchem cada lugar e a distância entre eles (px de arte).
const PROPS := {
	"home": Rect2i(0, 104, 16, 16), "work": Rect2i(16, 104, 16, 16), "school": Rect2i(32, 104, 16, 16),
	"market": Rect2i(48, 104, 16, 16), "clinic": Rect2i(64, 104, 16, 16), "barn": Rect2i(80, 104, 16, 16),
	"pen": Rect2i(96, 104, 16, 16), "pasture": Rect2i(96, 104, 16, 16), "refuge": Rect2i(112, 104, 16, 16),
}
const PROP_GAP := {"home": 200, "work": 30, "school": 24, "market": 30, "clinic": 24, "barn": 26, "pen": 200,
	"pasture": 160, "refuge": 26}
const SIGNS := {"work": Rect2i(8, 120, 8, 8), "school": Rect2i(16, 120, 8, 8), "market": Rect2i(24, 120, 8, 8),
	"clinic": Rect2i(32, 120, 8, 8), "barn": Rect2i(64, 120, 8, 8)}
const GRASS := [Rect2i(0, 88, 16, 16), Rect2i(16, 88, 16, 16), Rect2i(32, 88, 16, 16)]
const WATER := [Rect2i(48, 88, 16, 16), Rect2i(64, 88, 16, 16)]
const BANK := Rect2i(80, 88, 16, 16)
const PATH := Rect2i(96, 88, 16, 16)
const BRIDGE := Rect2i(112, 88, 16, 16)
const TREE := Rect2i(112, 104, 16, 16)
## Uma árvore solta a cada tantos tiles livres, em média.
const TREE_EVERY := 23


static func atlas_image() -> Image:
	var img := (load("res://assets/mundo.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Aparência de uma espécie. Sem população, o comportamento diz se é bicho ou gente.
static func look_for(species_id: String, profile: AbmProfile) -> String:
	if LOOKS.has(species_id):
		return species_id
	if species_id == "":
		match profile.movement:
			AbmConfig.Movement.CONFINED, AbmConfig.Movement.HERD:
				return "cattle"
			AbmConfig.Movement.TERRITORY:
				return "dog"
			AbmConfig.Movement.NOCTURNAL:
				return "wildlife"
	return "human"


static func frame_region(look: String, variant: int, frame: int) -> Rect2:
	var variants: Array = LOOKS[look]
	var first: Rect2i = variants[variant % variants.size()]
	return Rect2(first.position + Vector2i(frame * first.size.x, 0), first.size)


## Quadro no instante `time` (dias); `offset` desencontra os indivíduos.
static func frame_at(moving: bool, time: float, offset: int) -> int:
	if moving:
		return IDLE_FRAMES + (int(time * WALK_RATE) + offset) % WALK_FRAMES
	return (int(time * IDLE_RATE) + offset) % IDLE_FRAMES


## Chão, cenário e lugares numa imagem só. Um tile do mapa ocupa `scale` px de arte; o chão
## é pintado em quadros de 16 px, seja qual for a escala.
static func bake_ground(map: WorldMap, extent: Vector2, scale: float) -> Image:
	var atlas := atlas_image()
	var cols := ceili(extent.x / TILE)
	var rows := ceili(extent.y / TILE)
	var img := Image.create_empty(cols * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	var taken := {}
	if map != null:
		for z in map.zone_count():
			var r := _scaled(map.rect(z), scale / TILE).grow(0.5)
			for y in range(floori(r.position.y), ceili(r.end.y)):
				for x in range(floori(r.position.x), ceili(r.end.x)):
					taken[Vector2i(x, y)] = true
		for item in map.scenery:
			for cell in _cells(item["rect"], scale):
				taken[cell] = true
	for y in rows:
		for x in cols:
			var pick := _hash(x, y)
			img.blit_rect(atlas, GRASS[0 if pick % 9 > 2 else pick % 3], Vector2i(x, y) * TILE)
	if map != null:
		_paint_scenery(img, atlas, map, scale)
	for y in rows - 1:
		for x in cols:
			if map != null and not taken.has(Vector2i(x, y)) and _hash(x + 31, y + 17) % TREE_EVERY == 0:
				_stamp(img, atlas, TREE, Vector2i(x, y) * TILE)
	if map != null:
		var painted := {}
		for z in map.zone_count():
			# Quem trabalha nas baias usa o mesmo retângulo delas: vale o primeiro desenho.
			if not painted.has(map.rect(z)):
				painted[map.rect(z)] = true
				_paint_place(img, atlas, map.look[z], _scaled(map.rect(z), scale))
	return img


static func _hash(x: int, y: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663)) / 7


static func _scaled(r: Rect2, factor: float) -> Rect2:
	return Rect2(r.position * factor, r.size * factor)


## Quadros de 16 px cobertos por um retângulo em tiles.
static func _cells(tiles: Rect2i, scale: float) -> Array[Vector2i]:
	var r := Rect2i(_scaled(Rect2(tiles), scale / TILE))
	var out: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			out.append(Vector2i(x, y))
	return out


static func _stamp(img: Image, atlas: Image, region: Rect2i, at: Vector2i) -> void:
	img.blend_rect(atlas, region, at)


static func _paint_scenery(img: Image, atlas: Image, map: WorldMap, scale: float) -> void:
	var water := {}
	for item in map.scenery:
		if item["kind"] == "river":
			for cell in _cells(item["rect"], scale):
				water[cell] = true
	var banks: Array[Image] = [atlas.get_region(BANK)]
	for k in 3:
		var turned := banks[k].duplicate() as Image
		turned.rotate_90(CLOCKWISE)
		banks.append(turned)
	var sides := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for cell: Vector2i in water:
		img.blit_rect(atlas, WATER[_hash(cell.x, cell.y) % 2], cell * TILE)
		for k in 4:
			if not water.has(cell + sides[k]) and Rect2i(Vector2i.ZERO, img.get_size() / TILE).has_point(cell + sides[k]):
				img.blend_rect(banks[k], Rect2i(0, 0, TILE, TILE), cell * TILE)
	for item in map.scenery:
		if item["kind"] != "river":
			for cell in _cells(item["rect"], scale):
				img.blit_rect(atlas, BRIDGE if water.has(cell) else PATH, cell * TILE)


## Moldura em nove partes, móveis e placa de um lugar, no retângulo dele (px).
static func _paint_place(img: Image, atlas: Image, look: String, zone: Rect2) -> void:
	var a := Vector2i(zone.position.round())
	var size := Vector2i(zone.end.round()) - a
	var frame: Rect2i = PLACES[look]
	var y := 0
	while y < size.y:
		var sy := 0 if y == 0 else 16 if y >= size.y - 8 else 8
		var h := mini(8, size.y - 8 - y) if y < size.y - 8 else 8
		var x := 0
		while x < size.x:
			var sx := 0 if x == 0 else 16 if x >= size.x - 8 else 8
			var w := mini(8, size.x - 8 - x) if x < size.x - 8 else 8
			_stamp(img, atlas, Rect2i(frame.position + Vector2i(sx, sy), Vector2i(w, h)), a + Vector2i(x, y))
			x += w
		y += h
	var gap: int = PROP_GAP[look]
	var prop: Rect2i = PROPS[look]
	for py in range(6, size.y - 18, gap):
		for px in range(3, size.x - 18, gap):
			_stamp(img, atlas, prop, a + Vector2i(px, py))
	if SIGNS.has(look):
		_stamp(img, atlas, SIGNS[look], a + Vector2i(size.x / 2 - 4, 0))
