class_name WeaponData
extends Resource
## Arma corpo a corpo: alcance, peso, velocidade e dano por tipo.
## Golpes de lado e de cima usam swing_type; o de baixo é estocada (thrust_type).

@export var id: StringName = &""
@export var display_name: String = ""
## Alcance (m) do centro do corpo até onde a arma acerta.
@export var reach: float = 1.6
## Peso (kg). Multiplica o custo de stamina de quem bate e de quem bloqueia.
@export var weight: float = 1.0
## 1 = normal; maior = mais rápida (divide o tempo de armar e recuperar).
@export var speed: float = 1.0
@export var swing_type: CombatRules.DmgType = CombatRules.DmgType.CUT
@export var swing_damage: float = 25.0
@export var thrust_type: CombatRules.DmgType = CombatRules.DmgType.PIERCE
@export var thrust_damage: float = 22.0
## Aparência (malha feita por código): comprimento da lâmina e cor.
@export var blade_length: float = 0.8
@export var blade_color: Color = Color("#C9CED6")
@export var grip_color: Color = Color("#5A3A22")
## M7: lança de cavalaria (montado, o botão direito abaixa a lança para a carga).
@export var lance: bool = false


func type_for(dir: int) -> CombatRules.DmgType:
	return thrust_type if dir == CombatRules.Dir.DOWN else swing_type


func damage_for(dir: int) -> float:
	return thrust_damage if dir == CombatRules.Dir.DOWN else swing_damage


## Multiplicador de stamina pelo peso (1 kg = 1).
func weight_factor() -> float:
	return clampf(0.6 + weight * 0.4, 0.6, 2.5)
