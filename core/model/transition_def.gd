class_name TransitionDef
extends RefCounted
## Definição de uma transição entre compartimentos (lida do JSON).
##
## Fluxos (X = tamanho do compartimento de origem, r = taxa):
## - CONTACT:      r · X · Σⱼ κⱼ Yⱼ / N   (frequência) ou r · X · Σⱼ κⱼ Yⱼ (densidade)
## - SPONTANEOUS:  r · X   (progressão, recuperação, perda de imunidade)
## - INTERVENTION: r · X   (ex.: vacinação; matematicamente igual a SPONTANEOUS)
## - BIRTH:        r · N   (entra no destino; sem origem)
## - DEATH:        r · X   (sai do sistema; sem destino)

enum Type { CONTACT, SPONTANEOUS, BIRTH, DEATH, INTERVENTION }

const TYPE_NAMES := {
	"contact": Type.CONTACT,
	"spontaneous": Type.SPONTANEOUS,
	"birth": Type.BIRTH,
	"death": Type.DEATH,
	"intervention": Type.INTERVENTION,
}

var from_id: String = ""
var to_id: String = ""
var type: Type = Type.SPONTANEOUS
## Id de parâmetro ou expressão (ex.: "epsilon*nu").
var rate_expr: String = ""
## Rótulo didático do fluxo (ex.: "ε·ν·S"); gerado automaticamente se vazio.
var label: String = ""
## Forma k da distribuição Erlang do tempo de permanência: inteiro ou id de parâmetro.
var erlang_k: Variant = 1


func is_erlang() -> bool:
	return typeof(erlang_k) == TYPE_STRING or int(erlang_k) > 1
