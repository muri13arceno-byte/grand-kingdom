class_name Fighter
extends Node
## Lutador a pé. Fica como filho de um CharacterBody3D (jogador ou NPC) e guarda
## vida, stamina, arma e o estado do golpe. Quem controla (teclado ou IA) só chama
## start_attack / release_attack / start_block / kick; as regras estão em CombatRules.
## O modelo (facing_node) olha para +Z local: é a frente do golpe.

enum State { READY, WINDUP, RELEASE, RECOVER, BLOCK, STAGGER, KICK, DOWN }

const GROUP: StringName = &"fighters"
const KNOCKBACK_DECAY: float = 7.0

signal state_changed(state: State)
signal health_changed(health: float, max_health: float)
signal stamina_changed(stamina: float, max_stamina: float)
## Do lado de quem bate: o golpe chegou (ou não) em alguém.
signal attack_resolved(target: Fighter, result: CombatRules.Result, amount: int)
## Do lado de quem apanha.
signal hit_taken(attacker: Fighter, result: CombatRules.Result, amount: int, type: CombatRules.DmgType)
signal kicked(target: Fighter, guard_broken: bool)
signal downed
## Treino de habilidade pelo uso (ex.: &"esgrima", 1.0).
signal skill_used(skill: StringName, xp: float)

@export var weapon: WeaponData
@export var display_name: String = ""
@export var max_health: float = 100.0
## Redução por tipo de dano (CombatRules.DmgType -> 0..1).
@export var armor: Dictionary = {}
@export_range(1, 10) var forca: int = 5
@export_range(1, 10) var vigor: int = 5
@export_range(0, 100) var esgrima: int = 0
## Bloqueio automático: segurar o bloqueio defende qualquer lado (o jogador usa).
@export var auto_block: bool = false
## Nó que dá a frente do lutador (+Z local). Vazio = o corpo pai.
@export var facing_node: Node3D

var state: State = State.READY
var health: float = 100.0
var stamina: float = 100.0
var max_stamina: float = 100.0
## Direção do golpe atual (CombatRules.Dir) e do bloqueio.
var attack_dir: int = CombatRules.Dir.RIGHT
var block_dir: int = -1
## Tempo no estado atual e há quanto tempo o bloqueio está naquele lado.
var state_time: float = 0.0
var block_age: float = 0.0
## Empurrão a aplicar no corpo (m/s), some sozinho.
var knockback: Vector3 = Vector3.ZERO
## Quem pode ser alvo. Vazio = qualquer lutador do grupo.
var opponents: Array[Fighter] = []

var _release_wanted: bool = false
var _struck: bool = false
var _stagger_time: float = 0.0
var _since_spend: float = 99.0
var _hold_at_release: float = 0.0
## Dano do último golpe recebido (para quem bateu mostrar).
var last_hit_amount: int = 0


func _ready() -> void:
	add_to_group(GROUP)
	reset_full()


## Vida e stamina cheias, de pé e pronto.
func reset_full() -> void:
	max_stamina = CombatRules.max_stamina(vigor)
	health = max_health
	stamina = max_stamina
	knockback = Vector3.ZERO
	_set_state(State.READY)
	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, max_stamina)


func body() -> Node3D:
	return get_parent() as Node3D


func facing() -> Vector3:
	var n: Node3D = facing_node if facing_node != null else body()
	return n.global_basis.z if n != null else Vector3.FORWARD


func is_down() -> bool:
	return state == State.DOWN


func is_blocking() -> bool:
	return state == State.BLOCK


func is_attacking() -> bool:
	return state in [State.WINDUP, State.RELEASE]


## Pode começar um golpe, um chute ou um bloqueio agora.
func can_act() -> bool:
	return state in [State.READY, State.BLOCK]


## Fração do armar (0..1) e quanto do segurar extra já passou (0..1).
func windup_progress() -> float:
	return clampf(state_time / _windup_time(), 0.0, 1.0) if state == State.WINDUP else 0.0


func hold_amount() -> float:
	if state != State.WINDUP:
		return 0.0
	return clampf((state_time - _windup_time()) / (CombatRules.MAX_HOLD - _windup_time()), 0.0, 1.0)


func phase_progress() -> float:
	match state:
		State.WINDUP: return windup_progress()
		State.RELEASE: return clampf(state_time / _release_time(), 0.0, 1.0)
		State.RECOVER: return clampf(state_time / _recover_time(), 0.0, 1.0)
		State.KICK: return clampf(state_time / CombatRules.KICK_TIME, 0.0, 1.0)
		State.STAGGER: return clampf(state_time / maxf(_stagger_time, 0.01), 0.0, 1.0)
	return 0.0


# ---------------------------------------------------------------- comandos

## Começa a armar o golpe na direção dada. Do bloqueio, solta o bloqueio.
func start_attack(dir: int) -> bool:
	if not can_act() or stamina < CombatRules.MIN_TO_ACT or dir < 0:
		return false
	attack_dir = dir
	block_dir = -1
	_release_wanted = false
	_struck = false
	_set_state(State.WINDUP)
	return true


## Solta o golpe: sai assim que terminar de armar.
func release_attack() -> void:
	if state == State.WINDUP:
		_release_wanted = true


## Desiste do golpe armado (finta). Custa um pouco de stamina.
func feint() -> bool:
	if state != State.WINDUP:
		return false
	_spend(CombatRules.COST_FEINT)
	_set_state(State.READY)
	return true


## Levanta o bloqueio num lado. Armando um golpe, vira finta e bloqueia.
func start_block(dir: int) -> bool:
	if state == State.WINDUP:
		feint()
	if state != State.READY:
		return false
	block_dir = dir if dir >= 0 else CombatRules.Dir.UP
	block_age = 0.0
	_set_state(State.BLOCK)
	return true


## Troca o lado do bloqueio. Trocar de lado reabre a janela de aparar.
func set_block_dir(dir: int) -> void:
	if state == State.BLOCK and dir >= 0 and dir != block_dir:
		block_dir = dir
		block_age = 0.0


func stop_block() -> void:
	if state == State.BLOCK:
		block_dir = -1
		_set_state(State.READY)


func kick() -> bool:
	if not can_act() or stamina < CombatRules.MIN_TO_ACT:
		return false
	block_dir = -1
	_struck = false
	_spend(CombatRules.COST_KICK)
	_set_state(State.KICK)
	return true


# ---------------------------------------------------------------- recebendo

## Um golpe alcançou este lutador. Retorna o resultado e aplica o efeito.
func receive_attack(attacker: Fighter, dir: int, hold: float = 0.0) -> CombatRules.Result:
	if state == State.DOWN:
		return CombatRules.Result.MISS
	var w: WeaponData = attacker.weapon
	var cost: float = CombatRules.COST_BLOCK * w.weight_factor()
	var my_block: int = block_dir if state == State.BLOCK else -1
	if state == State.BLOCK and auto_block:
		my_block = CombatRules.incoming_side(dir)
	var result: CombatRules.Result = CombatRules.resolve(dir, my_block, block_age, stamina, cost, esgrima)
	var amount: int = 0
	var type: CombatRules.DmgType = w.type_for(dir)
	var push: Vector3 = _push_from(attacker)
	match result:
		CombatRules.Result.HIT:
			amount = CombatRules.damage(w.damage_for(dir), type, armor, attacker.forca, attacker.esgrima, hold)
			knockback += push * 2.2
			_take(amount, CombatRules.STAGGER_TIME)
		CombatRules.Result.BLOCKED:
			_spend(cost)
			knockback += push * 1.2
			skill_used.emit(&"esgrima", 1.0)
		CombatRules.Result.PARRIED:
			skill_used.emit(&"esgrima", 2.5)
		CombatRules.Result.GUARD_BROKEN:
			stamina = 0.0
			_since_spend = 0.0
			stamina_changed.emit(stamina, max_stamina)
			amount = int(ceil(CombatRules.damage(w.damage_for(dir), type, armor, attacker.forca, attacker.esgrima, hold) * 0.5))
			knockback += push * 2.6
			_take(amount, CombatRules.STAGGER_TIME * 1.3)
	last_hit_amount = amount
	hit_taken.emit(attacker, result, amount, type)
	return result


## Chute: quebra a guarda de quem bloqueia; em quem não bloqueia, só empurra.
func receive_kick(attacker: Fighter) -> bool:
	if state == State.DOWN:
		return false
	var broke: bool = state == State.BLOCK
	knockback += _push_from(attacker) * (3.4 if broke else 2.6)
	if broke:
		stamina = maxf(stamina - 20.0, 0.0)
		_since_spend = 0.0
		stamina_changed.emit(stamina, max_stamina)
	_take(3.0, CombatRules.STAGGER_TIME * (1.4 if broke else 0.9))
	return broke


# ---------------------------------------------------------------- tempo

func _physics_process(delta: float) -> void:
	tick(delta)


## Avança o tempo do lutador (separado de _physics_process para os testes).
func tick(delta: float) -> void:
	state_time += delta
	block_age += delta
	_since_spend += delta
	knockback = knockback.lerp(Vector3.ZERO, 1.0 - exp(-KNOCKBACK_DECAY * delta))
	if state != State.DOWN and _since_spend >= CombatRules.STAMINA_REGEN_DELAY and stamina < max_stamina:
		var rate: float = CombatRules.STAMINA_REGEN * (0.5 if state == State.BLOCK else 1.0)
		stamina = minf(stamina + rate * delta, max_stamina)
		stamina_changed.emit(stamina, max_stamina)
	match state:
		State.WINDUP:
			var armed: bool = state_time >= _windup_time()
			if armed and (_release_wanted or state_time >= CombatRules.MAX_HOLD):
				_spend(CombatRules.COST_ATTACK * weapon.weight_factor())
				_hold_at_release = hold_amount()
				_set_state(State.RELEASE)
		State.RELEASE:
			if not _struck and state_time >= _release_time() * 0.5:
				_struck = true
				_strike()
			if state == State.RELEASE and state_time >= _release_time():
				_set_state(State.RECOVER)
		State.RECOVER:
			if state_time >= _recover_time():
				_set_state(State.READY)
		State.KICK:
			if not _struck and state_time >= CombatRules.KICK_TIME * 0.4:
				_struck = true
				_kick_hit()
			if state_time >= CombatRules.KICK_TIME:
				_set_state(State.READY)
		State.STAGGER:
			if state_time >= _stagger_time:
				_set_state(State.READY)



func _strike() -> void:
	var target: Fighter = find_target(weapon.reach)
	if target == null:
		attack_resolved.emit(null, CombatRules.Result.MISS, 0)
		return
	var result: CombatRules.Result = target.receive_attack(self, attack_dir, _hold_at_release)
	var amount: int = target.last_hit_amount
	if result == CombatRules.Result.HIT or result == CombatRules.Result.GUARD_BROKEN:
		skill_used.emit(&"esgrima", 2.0)
	if result == CombatRules.Result.PARRIED:
		_stagger_time = CombatRules.PARRIED_STAGGER_TIME
		_set_state(State.STAGGER)
	attack_resolved.emit(target, result, amount)


func _kick_hit() -> void:
	var target: Fighter = find_target(CombatRules.KICK_REACH)
	if target == null:
		return
	var broke: bool = target.receive_kick(self)
	kicked.emit(target, broke)


## O adversário mais perto no alcance e no cone à frente.
func find_target(reach: float) -> Fighter:
	var me: Node3D = body()
	if me == null or not me.is_inside_tree():
		return null
	var pool: Array = opponents if not opponents.is_empty() else get_tree().get_nodes_in_group(GROUP)
	var best: Fighter = null
	var best_d: float = INF
	for f: Variant in pool:
		var other: Fighter = f as Fighter
		if other == null or other == self or other.is_down() or other.body() == null:
			continue
		var at: Vector3 = other.body().global_position
		if not CombatRules.in_reach(me.global_position, facing(), at, reach):
			continue
		var d: float = me.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = other
	return best


func _take(amount: float, stagger: float) -> void:
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	block_dir = -1
	if health <= 0.0:
		_set_state(State.DOWN)
		downed.emit()
		return
	_stagger_time = stagger
	_set_state(State.STAGGER)


func _spend(amount: float) -> void:
	stamina = maxf(stamina - amount, 0.0)
	_since_spend = 0.0
	stamina_changed.emit(stamina, max_stamina)


func _push_from(attacker: Fighter) -> Vector3:
	var a: Node3D = attacker.body()
	var me: Node3D = body()
	if a == null or me == null:
		return Vector3.ZERO
	var d: Vector3 = me.global_position - a.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO


func _set_state(s: State) -> void:
	state = s
	state_time = 0.0
	state_changed.emit(s)


func _speed() -> float:
	return weapon.speed if weapon != null else 1.0


func _windup_time() -> float:
	return CombatRules.WINDUP_TIME / _speed()


func _release_time() -> float:
	return CombatRules.RELEASE_TIME / _speed()


func _recover_time() -> float:
	return CombatRules.RECOVER_TIME / _speed()
