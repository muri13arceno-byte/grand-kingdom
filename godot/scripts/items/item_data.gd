class_name ItemData
extends Resource
## Um tipo de item (o que é, quanto pesa, quanto vale). O item que o jogador
## carrega (com o desgaste dele) é uma entrada do Inventory que aponta para isto.
## Preços em cobres (100 cobres = 1 prata), como no resto do jogo.

enum Kind { MISC, WEAPON, SHIELD, HEAD, BODY, BANDAGE, FOOD }

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.MISC
## Peso (kg).
@export var weight: float = 0.5
## Valor em cobres (base do preço do conserto).
@export var value: int = 1
## Desgaste máximo (0 = não desgasta).
@export var max_durability: float = 0.0
## Arma: os números do golpe.
@export var weapon: WeaponData
## Armadura (elmo, gambeson) e escudo: redução por tipo de dano (0..1).
@export_range(0.0, 0.9) var armor_cut: float = 0.0
@export_range(0.0, 0.9) var armor_pierce: float = 0.0
@export_range(0.0, 0.9) var armor_blunt: float = 0.0
## Escudo: multiplica o fôlego gasto ao bloquear com ele.
@export var block_cost_mult: float = 1.0
## Aparência (malha feita por código).
@export var color: Color = Color("#8A6A48")
@export var trim_color: Color = Color("#5A3A22")
## Itens que se juntam numa pilha (ataduras).
@export var stackable: bool = false
## Comida e bebida (M6): quanto devolve de vida e de fôlego ao comer.
@export var food_health: float = 0.0
@export var food_stamina: float = 0.0
## Esquenta quem dorme ao relento no frio (capa de lã).
@export var warm: bool = false
## Grupo para os preços por região e estação ("" = pelo tipo do item).
@export var category: StringName = &""


## Grupo de preço: comida, ferro, pano, remedio ou "" (sem ajuste).
func price_category() -> StringName:
	if category != &"":
		return category
	match kind:
		Kind.FOOD: return &"comida"
		Kind.WEAPON, Kind.SHIELD, Kind.HEAD: return &"ferro"
		Kind.BODY: return &"pano"
		Kind.BANDAGE: return &"remedio"
	return &""


## Encaixe de equipamento deste item (vazio = não se equipa).
func slot() -> StringName:
	match kind:
		Kind.WEAPON: return &"arma"
		Kind.SHIELD: return &"escudo"
		Kind.HEAD: return &"cabeca"
		Kind.BODY: return &"corpo"
	return &""


func armor() -> Dictionary:
	return {CombatRules.DmgType.CUT: armor_cut, CombatRules.DmgType.PIERCE: armor_pierce,
		CombatRules.DmgType.BLUNT: armor_blunt}


func has_durability() -> bool:
	return max_durability > 0.0
