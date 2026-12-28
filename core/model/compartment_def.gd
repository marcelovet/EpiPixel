class_name CompartmentDef
extends RefCounted
## Definição de um compartimento (lido do JSON).

var id: String
var name_key: String
var color: Color:
	get:
		return Settings.compartment_color(id, color)
## Forma usada junto com a cor (acessibilidade para daltônicos):
## "circle", "triangle", "square", "diamond", "cross", "hexagon" ou "x".
var shape: String
## Carrega infecção (entra na matriz de próxima geração), ex.: E e I.
var infected: bool
## Infectividade relativa κ: número ou id de parâmetro (0 = não transmite).
var infectivity: Variant
## Conta na população viva N (falso para óbitos por doença, ex.: D).
var alive: bool

const SHAPES := ["circle", "triangle", "square", "diamond", "cross", "hexagon", "x"]


static func from_dict(d: Dictionary) -> CompartmentDef:
	var c := CompartmentDef.new()
	c.id = str(d.get("id", ""))
	c.name_key = str(d.get("name", ""))
	c.color = Color.from_string(str(d.get("color", "#ffffff")), Color.WHITE)
	c.shape = str(d.get("shape", "circle"))
	c.infected = bool(d.get("infected", false))
	c.infectivity = d.get("infectivity", 0.0)
	c.alive = bool(d.get("alive", true))
	return c


func is_infectious() -> bool:
	return typeof(infectivity) == TYPE_STRING or float(infectivity) > 0.0
