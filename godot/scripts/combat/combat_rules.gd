class_name CombatRules
extends RefCounted
## Regras puras do combate a pé (sem nós): direções, bloqueio, aparar, dano por
## tipo e custos de stamina. Tudo estático para os testes headless.
##
## Direção do golpe = o lado de onde o golpe SAI, visto por quem ataca
## (LEFT = arma armada à esquerda do atacante). Quem defende vê o mesmo golpe
## vindo do lado oposto: um golpe da esquerda do atacante chega pela direita
## do defensor. Por isso o bloqueio certo é incoming_side(dir).

enum Dir { UP, DOWN, LEFT, RIGHT }
enum DmgType { CUT, PIERCE, BLUNT }
enum Result { HIT, BLOCKED, PARRIED, GUARD_BROKEN, MISS }

const DIR_NAMES: Dictionary[Dir, String] = {Dir.UP: "cima", Dir.DOWN: "baixo", Dir.LEFT: "esquerda", Dir.RIGHT: "direita"}
const TYPE_NAMES: Dictionary[DmgType, String] = {DmgType.CUT: "corte", DmgType.PIERCE: "perfuração", DmgType.BLUNT: "impacto"}

## Movimento mínimo do mouse/analógico para escolher uma direção.
const AIM_DEADZONE: float = 0.25
## Bloqueio levantado há no máximo isto (s) quando o golpe chega = aparar.
const PARRY_WINDOW: float = 0.22
## Cada ponto de Esgrima soma isto à janela de aparar (100 pontos = +0,1 s).
const PARRY_PER_SKILL: float = 0.001

## Stamina: máximo, recuperação e custos.
const STAMINA_BASE: float = 80.0
const STAMINA_PER_VIGOR: float = 5.0
const STAMINA_REGEN: float = 24.0       # por segundo
const STAMINA_REGEN_DELAY: float = 0.7  # segundos sem gastar antes de voltar
const COST_ATTACK: float = 14.0         # por golpe (vezes o peso da arma)
const COST_BLOCK: float = 10.0          # por golpe aparado no bloqueio (vezes o peso da arma de quem bate)
const COST_KICK: float = 18.0
const COST_FEINT: float = 6.0
## Abaixo disto não dá para atacar nem chutar.
const MIN_TO_ACT: float = 8.0

## Tempo das fases do golpe (s), antes do multiplicador de velocidade da arma.
const WINDUP_TIME: float = 0.42
const MAX_HOLD: float = 1.6
const RELEASE_TIME: float = 0.2
const RECOVER_TIME: float = 0.36
const STAGGER_TIME: float = 0.6
const PARRIED_STAGGER_TIME: float = 0.85
const KICK_TIME: float = 0.5
const KICK_REACH: float = 1.35
## Empurrão com escudo (F com escudo): mais alcance e mais fôlego que o chute.
const BASH_REACH: float = 1.5
const COST_BASH: float = 22.0
## Golpe segurado até o fim bate até isto a mais.
const HOLD_BONUS: float = 0.25

## Cone à frente do atacante em que o golpe acerta (graus para cada lado).
const HIT_ARC_DEG: float = 65.0


## Direção pela entrada (mouse ou analógico). Eixo y para baixo, como na tela.
## Retorna -1 quando o movimento é pequeno demais para decidir.
static func dir_from_vector(v: Vector2, deadzone: float = AIM_DEADZONE) -> int:
	if v.length() < deadzone:
		return -1
	if absf(v.x) > absf(v.y):
		return Dir.RIGHT if v.x > 0.0 else Dir.LEFT
	return Dir.DOWN if v.y > 0.0 else Dir.UP


## Lado por onde o golpe chega a quem defende (esquerda e direita trocam).
static func incoming_side(attack_dir: int) -> int:
	match attack_dir:
		Dir.LEFT: return Dir.RIGHT
		Dir.RIGHT: return Dir.LEFT
	return attack_dir


static func parry_window(esgrima: int) -> float:
	return PARRY_WINDOW + clampi(esgrima, 0, 100) * PARRY_PER_SKILL


static func max_stamina(vigor: int) -> float:
	return STAMINA_BASE + clampi(vigor, 1, 10) * STAMINA_PER_VIGOR


## Lado oposto (o único que o escudo não cobre).
static func opposite(dir: int) -> int:
	match dir:
		Dir.UP: return Dir.DOWN
		Dir.DOWN: return Dir.UP
		Dir.LEFT: return Dir.RIGHT
	return Dir.LEFT


## O bloqueio num lado para o golpe? Sem escudo, só o lado certo; com escudo
## (escolha 1A do M4), o lado escolhido e os dois vizinhos, menos o oposto.
static func covers(block_dir: int, attack_dir: int, shield: bool = false) -> bool:
	if block_dir < 0:
		return false
	var side: int = incoming_side(attack_dir)
	if block_dir == side:
		return true
	return shield and block_dir != opposite(side)


## Resultado de um golpe que alcançou o defensor.
## block_dir: lado bloqueado (-1 = sem bloqueio); block_age: há quanto tempo (s)
## o bloqueio está levantado naquele lado. shield: defensor com escudo inteiro.
## Aparar só vale no lado exato, com ou sem escudo.
static func resolve(attack_dir: int, block_dir: int, block_age: float, defender_stamina: float,
		block_cost: float, esgrima: int = 0, shield: bool = false) -> Result:
	if not covers(block_dir, attack_dir, shield):
		return Result.HIT
	if block_dir == incoming_side(attack_dir) and block_age <= parry_window(esgrima):
		return Result.PARRIED
	if defender_stamina < block_cost:
		return Result.GUARD_BROKEN
	return Result.BLOCKED


## Dano final: base da arma pelo tipo, mais força e Esgrima, menos a armadura.
## armor: tipo -> redução de 0 a 1. hold: 0..1 (golpe segurado).
static func damage(base: float, type: DmgType, armor: Dictionary, forca: int = 5, esgrima: int = 0,
		hold: float = 0.0) -> int:
	var mult: float = 1.0 + (clampi(forca, 1, 10) - 5) * 0.04 + clampi(esgrima, 0, 100) * 0.003
	mult *= 1.0 + clampf(hold, 0.0, 1.0) * HOLD_BONUS
	var reduction: float = clampf(float(armor.get(type, 0.0)), 0.0, 0.9)
	return maxi(int(round(base * mult * (1.0 - reduction))), 1)


## Golpe acerta se o alvo estiver no alcance e no cone à frente.
static func in_reach(from: Vector3, facing: Vector3, to: Vector3, reach: float) -> bool:
	var flat: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	if flat.length() > reach:
		return false
	var f: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	if flat.length() < 0.05 or f == Vector3.ZERO:
		return true
	return rad_to_deg(f.angle_to(flat.normalized())) <= HIT_ARC_DEG
