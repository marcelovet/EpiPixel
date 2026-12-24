class_name WorldMap
extends RefCounted
## Mapa com lugares (data/mapas/*.json): zonas retangulares em tiles, cada uma com tipo,
## capacidade e espécies que a usam. Imutável depois de lido: as réplicas o compartilham.
## `radius` é o raio de contato sugerido, porque a escala do mapa é arbitrária.

enum Kind { HOME, WORK, SCHOOL, MARKET, PASTURE, PEN, REFUGE }

const DATA_DIR := "res://data/mapas"
const KIND_IDS := ["home", "work", "school", "market", "pasture", "pen", "refuge"]
const KIND_NAMES := ["ZONE_HOME", "ZONE_WORK", "ZONE_SCHOOL", "ZONE_MARKET", "ZONE_PASTURE", "ZONE_PEN", "ZONE_REFUGE"]
const MAX_SIZE := 128.0
## Aparências além dos próprios tipos de lugar, e o cenário. Só o desenho os consulta: o rio
## não barra ninguém.
const EXTRA_LOOKS := ["clinic", "barn"]
const SCENERY_KINDS := ["river", "path"]

var id: String = ""
var name_key: String = ""
var description_key: String = ""
var width: float = 0.0
var height: float = 0.0
var radius: float = 0.0
## Por zona: tipo, limites, capacidade e espécies (vazio = todas).
var kind := PackedInt32Array()
var x0 := PackedFloat64Array()
var y0 := PackedFloat64Array()
var x1 := PackedFloat64Array()
var y1 := PackedFloat64Array()
var zone_capacity := PackedInt32Array()
var zone_species: Array[PackedStringArray] = []
## Por zona, o desenho (o próprio tipo ou um de EXTRA_LOOKS).
var look := PackedStringArray()
## Cenário: {"kind": um de SCENERY_KINDS, "rect": Rect2i em tiles}.
var scenery: Array[Dictionary] = []
var error: String = ""


static func list_files() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(DATA_DIR):
		if f.ends_with(".json"):
			out.append(DATA_DIR.path_join(f))
	out.sort()
	return out


## O mapa com esse id; null se não houver.
static func find(map_id: String) -> WorldMap:
	for path in list_files():
		var map := load_file(path)
		if map.error == "" and map.id == map_id:
			return map
	return null


static func load_file(path: String) -> WorldMap:
	var data: Variant = null
	if FileAccess.file_exists(path):
		data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		var bad := WorldMap.new()
		bad.error = "não foi possível ler %s como objeto JSON" % path
		return bad
	return parse(data)


static func parse(d: Dictionary) -> WorldMap:
	var m := WorldMap.new()
	m.id = str(d.get("id", ""))
	m.name_key = str(d.get("name", ""))
	m.description_key = str(d.get("description", ""))
	m.width = float(d.get("width", 0.0))
	m.height = float(d.get("height", 0.0))
	m.radius = float(d.get("radius", 0.0))
	m.error = m._validate()
	for z: Dictionary in d.get("zones", []):
		if m.error == "":
			m.error = m._add(z)
	for item: Dictionary in d.get("scenery", []):
		if m.error == "":
			m.error = m._add_scenery(item)
	if m.error == "" and m.zone_count() == 0:
		m.error = "o mapa %s não tem zonas" % m.id
	return m


func _validate() -> String:
	if id == "":
		return "mapa sem id"
	if width <= 0.0 or height <= 0.0 or width > MAX_SIZE or height > MAX_SIZE:
		return "o mapa %s precisa de largura e altura entre 0 e %d tiles" % [id, int(MAX_SIZE)]
	if radius <= 0.0:
		return "o mapa %s precisa de um raio de contato > 0" % id
	return ""


## Acrescenta uma zona ou uma grade delas ("repeat": cols, rows, dx, dy).
func _add(z: Dictionary) -> String:
	var k := KIND_IDS.find(str(z.get("kind", "")))
	if k < 0:
		return "tipo de zona desconhecido no mapa %s: '%s'" % [id, z.get("kind", "")]
	var w := float(z.get("w", 0.0))
	var h := float(z.get("h", 0.0))
	var places := int(z.get("capacity", 0))
	if w <= 0.0 or h <= 0.0 or places <= 0:
		return "zona %s do mapa %s precisa de largura, altura e capacidade > 0" % [KIND_IDS[k], id]
	var drawn := str(z.get("look", KIND_IDS[k]))
	if drawn != KIND_IDS[k] and not drawn in EXTRA_LOOKS:
		return "aparência desconhecida no mapa %s: '%s'" % [id, drawn]
	var grid: Dictionary = z.get("repeat", {})
	for row in maxi(1, int(grid.get("rows", 1))):
		for col in maxi(1, int(grid.get("cols", 1))):
			var x := float(z.get("x", 0.0)) + col * float(grid.get("dx", w))
			var y := float(z.get("y", 0.0)) + row * float(grid.get("dy", h))
			if x < 0.0 or y < 0.0 or x + w > width + 1e-6 or y + h > height + 1e-6:
				return "zona %s fora do mapa %s em (%s, %s)" % [KIND_IDS[k], id, x, y]
			kind.append(k)
			x0.append(x)
			y0.append(y)
			x1.append(x + w)
			y1.append(y + h)
			zone_capacity.append(places)
			zone_species.append(PackedStringArray(z.get("species", [])))
			look.append(drawn)
	return ""


func _add_scenery(item: Dictionary) -> String:
	var r := Rect2i(int(item.get("x", 0)), int(item.get("y", 0)), int(item.get("w", 0)), int(item.get("h", 0)))
	if not str(item.get("kind", "")) in SCENERY_KINDS:
		return "cenário desconhecido no mapa %s: '%s'" % [id, item.get("kind", "")]
	if not r.has_area() or not Rect2i(0, 0, int(width), int(height)).encloses(r):
		return "cenário fora do mapa %s: %s" % [id, r]
	scenery.append({"kind": str(item["kind"]), "rect": r})
	return ""


func zone_count() -> int:
	return kind.size()


func rect(z: int) -> Rect2:
	return Rect2(x0[z], y0[z], x1[z] - x0[z], y1[z] - y0[z])


## Primeira zona que contém o ponto, na ordem do arquivo; −1 fora de todas.
func zone_at(x: float, y: float) -> int:
	for z in kind.size():
		if x >= x0[z] and x <= x1[z] and y >= y0[z] and y <= y1[z]:
			return z
	return -1


## Zonas de um tipo que a espécie usa. Sem população (`species_id` vazio), todas servem.
func zones_for(zone_kind: Kind, species_id: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for z in kind.size():
		if kind[z] == zone_kind and (species_id == "" or zone_species[z].is_empty() or species_id in zone_species[z]):
			out.append(z)
	return out


func capacity(zone_kind: Kind, species_id: String) -> int:
	var total := 0
	for z in zones_for(zone_kind, species_id):
		total += zone_capacity[z]
	return total


## Zona de cada um de `count` indivíduos: em proporção à capacidade (maiores restos),
## também quando ela é excedida, e em ordem sorteada. −1 se a espécie não tem zona do tipo.
func assign(zone_kind: Kind, species_id: String, count: int, rng: Rng) -> PackedInt32Array:
	var out := PackedInt32Array()
	var zones := zones_for(zone_kind, species_id)
	if zones.is_empty():
		out.resize(count)
		out.fill(-1)
		return out
	var total := float(capacity(zone_kind, species_id))
	var remainders: Array[Vector2] = []
	for z in zones:
		var share := count * zone_capacity[z] / total
		for k in int(share):
			out.append(z)
		remainders.append(Vector2(share - int(share), -z))
	remainders.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a > b)
	for i in count - out.size():
		out.append(-int(remainders[i % remainders.size()].y))
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held := out[i]
		out[i] = out[j]
		out[j] = held
	return out


## Verdadeiro se duas casas ficam a menos de `distance`: haveria contato através da parede.
func homes_closer_than(distance: float) -> bool:
	var homes: Array[Rect2] = []
	for z in kind.size():
		if kind[z] == Kind.HOME:
			homes.append(rect(z).grow(0.5 * distance - 1e-4))
	for a in homes.size():
		for b in a:
			if homes[a].intersects(homes[b]):
				return true
	return false
