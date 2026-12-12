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
## Um golpe abriu uma ferida (ver Wounds).
signal wounded(wound: Dictionary)
## Ferida grave sarou: fica a cicatriz.
signal scarred(wound: Dictionary)
## Desgaste do equipamento: encaixe (arma, escudo, cabeca, corpo) e quanto.
signal gear_worn(slot: StringName, amount: float)
## M7: golpe montado rápido demais bateu em escudo (o braço fica sem atacar um tempo).
signal jolted

@export var weapon: WeaponData
@export var display_name: String = ""
@export var max_health: float = 100.0
## Redução por tipo de dano (CombatRules.DmgType -> 0..1).
@export var armor: Dictionary = {}
@export_range(1, 10) var forca: int = 5
@export_range(1, 10) var vigor: int = 5
@export_range(0, 100) var esgrima: int = 0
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
## Escudo equipado (null = sem). Quebrado não cobre mais nada.
var shield: ItemData = null
var shield_broken: bool = false
## Armadura por parte do corpo (cabeca/tronco/braco/perna -> tipo -> redução).
## Parte que não está aqui usa `armor`.
var armor_by_part: Dictionary = {}
## Estado da arma (0 = quebrada: bate pela metade).
var weapon_condition: float = 1.0
var wounds: Wounds = Wounds.new()
## Armadura vestida: multiplica a recuperação do fôlego.
var regen_mult: float = 1.0
## Vida volta devagar sozinha depois de um tempo sem apanhar (até o limite das feridas).
var regen_health: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _release_wanted: bool = false
var _struck: bool = false
var _stagger_time: float = 0.0
var _since_spend: float = 99.0
var _hold_at_release: float = 0.0
var _since_hurt: float = 99.0
var _bashing: bool = false

## M7, a cavalo: velocidade do cavalo (zero = a pé), alcance extra do golpe
## montado e o bônus de velocidade do último golpe (0 = nenhum).
var mount_velocity: Vector3 = Vector3.ZERO
var reach_bonus: float = 0.0
var last_mount_bonus: float = 0.0
var _mount_mult: float = 1.0

const HEALTH_REGEN: float = 1.5
const HEALTH_REGEN_DELAY: float = 6.0
## Dano do último golpe recebido (para quem bateu mostrar).
var last_hit_amount: int = 0
## M10: se tinha escudo na hora do golpe (o desgaste pode quebrá-lo antes do som).
var last_block_shield: bool = false
## Quem deu o golpe que derrubou (null se caiu sangrando).
## Lado na batalha (M9): -1 = nenhum. Quem tem o mesmo lado não se atropela
## nem se acerta com a lança a cavalo.
var team: int = -1
var downed_by: Fighter = null
var _incoming: Fighter = null


func _ready() -> void:
	add_to_group(GROUP)
	reset_full()
	# M10: sons de espada, escudo e golpe (o Sfx decide se dá para ouvir).
	hit_taken.connect(func(_a: Fighter, result: CombatRules.Result, _amount: int, type: CombatRules.DmgType) -> void:
		Sfx.fighter_hit(self, result, type))
	attack_resolved.connect(func(target: Fighter, result: CombatRules.Result, _amount: int) -> void:
		if target == null or result == CombatRules.Result.MISS:
			Sfx.fighter_swing(self))
	kicked.connect(func(target: Fighter, _broke: bool) -> void:
		Sfx.fighter_hit(target, CombatRules.Result.HIT, CombatRules.DmgType.BLUNT))


## Vida (até o limite das feridas) e stamina cheias, de pé e pronto.
func reset_full() -> void:
	_update_max_stamina()
	health = wounds.health_cap(max_health) if wounds != null else max_health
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


## Com escudo inteiro.
func has_shield() -> bool:
	return shield != null and not shield_broken


## Armadura que vale numa parte do corpo.
func armor_for(part: StringName) -> Dictionary:
	return armor_by_part.get(part, armor)


## Multiplicador do dano dos golpes deste lutador (arma quebrada, braço quebrado).
func damage_mult() -> float:
	return (0.5 if weapon_condition <= 0.0 else 1.0) * (wounds.arm_mult() if wounds != null else 1.0) * _mount_mult


## Encaixe de armadura que protege a parte (vazio = nenhum).
static func armor_slot(part: StringName) -> StringName:
	match part:
		&"cabeca": return &"cabeca"
		&"tronco", &"braco": return &"corpo"
	return &""


## O chute atual é um empurrão com escudo.
func is_bashing() -> bool:
	return state == State.KICK and _bashing


func is_attacking() -> bool:
	return state in [State.WINDUP, State.RELEASE]


## Desiste do golpe ou do chute em andamento (fim de luta): não bate em ninguém.
func cancel_attack() -> void:
	if state in [State.WINDUP, State.RELEASE, State.KICK]:
		_set_state(State.READY)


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
	_bashing = has_shield()
	_spend(CombatRules.COST_BASH if _bashing else CombatRules.COST_KICK)
	_set_state(State.KICK)
	return true


# ---------------------------------------------------------------- recebendo

## Um golpe alcançou este lutador. Retorna o resultado e aplica o efeito.
func receive_attack(attacker: Fighter, dir: int, hold: float = 0.0) -> CombatRules.Result:
	_incoming = attacker
	last_block_shield = has_shield()
	if state == State.DOWN:
		return CombatRules.Result.MISS
	var w: WeaponData = attacker.weapon
	var cost: float = CombatRules.COST_BLOCK * w.weight_factor() * (shield.block_cost_mult if has_shield() else 1.0)
	var my_block: int = block_dir if state == State.BLOCK else -1
	var result: CombatRules.Result = CombatRules.resolve(dir, my_block, block_age, stamina, cost, esgrima,
			has_shield())
	var amount: int = 0
	var type: CombatRules.DmgType = w.type_for(dir)
	var push: Vector3 = _push_from(attacker)
	var part: StringName = Wounds.part_for(dir, rng.randf())
	var base: float = w.damage_for(dir) * attacker.damage_mult()
	match result:
		CombatRules.Result.HIT:
			amount = CombatRules.damage(base, type, armor_for(part), attacker.forca, attacker.esgrima, hold)
			knockback += push * 2.2
			_hurt_at(part, type, amount, base)
			_take(amount, CombatRules.STAGGER_TIME)
		CombatRules.Result.BLOCKED:
			_spend(cost)
			knockback += push * 1.2
			skill_used.emit(&"esgrima", 1.0)
			# O escudo apara o golpe e lasca; sem escudo, a arma é que sofre.
			if has_shield():
				gear_worn.emit(&"escudo", base * 0.12)
			else:
				gear_worn.emit(&"arma", base * 0.05)
		CombatRules.Result.PARRIED:
			skill_used.emit(&"esgrima", 2.5)
		CombatRules.Result.GUARD_BROKEN:
			stamina = 0.0
			_since_spend = 0.0
			stamina_changed.emit(stamina, max_stamina)
			amount = int(ceil(CombatRules.damage(base, type, armor_for(part), attacker.forca, attacker.esgrima, hold) * 0.5))
			knockback += push * 2.6
			_hurt_at(part, type, amount, base * 0.5)
			_take(amount, CombatRules.STAGGER_TIME * 1.3)
	last_hit_amount = amount
	hit_taken.emit(attacker, result, amount, type)
	return result


## Ferida e desgaste da armadura onde o golpe pegou.
func _hurt_at(part: StringName, type: CombatRules.DmgType, amount: int, base: float) -> void:
	var slot: StringName = armor_slot(part)
	if slot != &"":
		gear_worn.emit(slot, base * 0.1)
	if wounds == null:
		return
	var wound: Dictionary = Wounds.make(type, amount, part, max_health)
	if not wound.is_empty():
		wounds.add(wound)
		wounded.emit(wound)


## Chute: quebra a guarda de quem bloqueia; em quem não bloqueia, só empurra.
## Empurrão com escudo (bash): empurra mais longe e derruba a guarda por mais tempo.
func receive_kick(attacker: Fighter, bash: bool = false) -> bool:
	_incoming = attacker
	if state == State.DOWN:
		return false
	var broke: bool = state == State.BLOCK
	knockback += _push_from(attacker) * (3.4 if broke else 2.6) * (1.2 if bash else 1.0)
	if broke:
		stamina = maxf(stamina - (28.0 if bash else 20.0), 0.0)
		_since_spend = 0.0
		stamina_changed.emit(stamina, max_stamina)
	_take(5.0 if bash else 3.0, CombatRules.STAGGER_TIME * (1.4 if broke else 0.9) * (1.2 if bash else 1.0))
	return broke


## M7: ponta de lança de quem vem a cavalo. damage já com velocidade e pontaria;
## charge = veio a galope (derruba). Escudo levantado segura a ponta, mas quem
## segura voa longe e fica sem fôlego.
func receive_charge(attacker: Fighter, damage: float, charge: bool) -> CombatRules.Result:
	_incoming = attacker
	last_block_shield = has_shield()
	if state == State.DOWN:
		return CombatRules.Result.MISS
	var push: Vector3 = _push_from(attacker)
	var result: CombatRules.Result = CombatRules.Result.HIT
	var amount: int = 0
	if state == State.BLOCK and has_shield():
		result = CombatRules.Result.BLOCKED
		stamina = maxf(stamina - (35.0 if charge else 15.0), 0.0)
		_since_spend = 0.0
		stamina_changed.emit(stamina, max_stamina)
		gear_worn.emit(&"escudo", damage * 0.3)
		knockback += push * (4.5 if charge else 2.0)
		_take(0.0, CombatRules.STAGGER_TIME * (2.2 if charge else 1.0))
	else:
		amount = CombatRules.damage(damage, CombatRules.DmgType.PIERCE, armor_for(&"tronco"), attacker.forca)
		knockback += push * (5.5 if charge else 2.2)
		_hurt_at(&"tronco", CombatRules.DmgType.PIERCE, amount, damage)
		_take(amount, CombatRules.STAGGER_TIME * (2.6 if charge else 1.0))
	last_hit_amount = amount
	hit_taken.emit(attacker, result, amount, CombatRules.DmgType.PIERCE)
	return result


## M7: atropelado por um cavalo a trote ou mais rápido.
func receive_trample(attacker: Fighter, speed: float) -> void:
	_incoming = attacker
	if state == State.DOWN:
		return
	knockback += _push_from(attacker) * clampf(speed * 0.7, 2.0, 7.0)
	var amount: int = int(round(2.0 + speed * 0.6))
	last_hit_amount = amount
	_take(amount, CombatRules.STAGGER_TIME * 1.8)
	hit_taken.emit(attacker, CombatRules.Result.HIT, amount, CombatRules.DmgType.BLUNT)


## M9: flecha. `from` é de onde veio (o arqueiro). O escudo segura se estiver
## virado para lá e levantado (ou na parede de escudos: `wall`).
func receive_missile(attacker: Fighter, damage: float, from: Vector3, wall: bool = false) -> CombatRules.Result:
	_incoming = attacker
	last_block_shield = has_shield()
	if state == State.DOWN or body() == null:
		return CombatRules.Result.MISS
	var to_src: Vector3 = from - body().global_position
	if has_shield() and WarRules.shield_stops_arrow(facing(), to_src, is_blocking() or wall):
		_spend(4.0)
		gear_worn.emit(&"escudo", damage * 0.15)
		last_hit_amount = 0
		hit_taken.emit(attacker, CombatRules.Result.BLOCKED, 0, CombatRules.DmgType.PIERCE)
		return CombatRules.Result.BLOCKED
	var part: StringName = WarRules.arrow_part(rng.randf())
	var amount: int = CombatRules.damage(damage, CombatRules.DmgType.PIERCE, armor_for(part), 5)
	_hurt_at(part, CombatRules.DmgType.PIERCE, amount, damage)
	_take(amount, CombatRules.STAGGER_TIME * 0.5)
	last_hit_amount = amount
	hit_taken.emit(attacker, CombatRules.Result.HIT, amount, CombatRules.DmgType.PIERCE)
	return CombatRules.Result.HIT


# ---------------------------------------------------------------- tempo

func _physics_process(delta: float) -> void:
	tick(delta)


## Avança o tempo do lutador (separado de _physics_process para os testes).
func tick(delta: float) -> void:
	state_time += delta
	block_age += delta
	_since_spend += delta
	_since_hurt += delta
	knockback = knockback.lerp(Vector3.ZERO, 1.0 - exp(-KNOCKBACK_DECAY * delta))
	_tick_wounds(delta)
	if state != State.DOWN and _since_spend >= CombatRules.STAMINA_REGEN_DELAY and stamina < max_stamina:
		var rate: float = CombatRules.STAMINA_REGEN * regen_mult * (0.5 if state == State.BLOCK else 1.0)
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



## Feridas: sangramento tira vida, febre tira fôlego, ferida grave que sara vira cicatriz.
func _tick_wounds(delta: float) -> void:
	if wounds == null:
		return
	for scar: Dictionary in wounds.tick(delta):
		scarred.emit(scar)
	_update_max_stamina()
	if state == State.DOWN:
		return
	var bleed: float = wounds.bleed_rate()
	if bleed > 0.0:
		health = maxf(health - bleed * delta, 0.0)
		health_changed.emit(health, max_health)
		if health <= 0.0:
			block_dir = -1
			downed_by = null
			_set_state(State.DOWN)
			downed.emit()
	elif regen_health and _since_hurt >= HEALTH_REGEN_DELAY:
		var cap: float = wounds.health_cap(max_health)
		if health < cap:
			health = minf(health + HEALTH_REGEN * delta, cap)
			health_changed.emit(health, max_health)


func _update_max_stamina() -> void:
	var m: float = CombatRules.max_stamina(vigor) * (wounds.stamina_mult() if wounds != null else 1.0)
	if not is_equal_approx(m, max_stamina):
		max_stamina = m
		if stamina > m:
			stamina = m
		stamina_changed.emit(stamina, max_stamina)


func _strike() -> void:
	var target: Fighter = find_target(weapon.reach + reach_bonus)
	if target == null:
		attack_resolved.emit(null, CombatRules.Result.MISS, 0)
		return
	# A cavalo: o golpe leva a velocidade do cavalo junto (escolha 2A do M7).
	last_mount_bonus = 0.0
	if mount_velocity.length_squared() > 0.0001 and body() != null and target.body() != null:
		var to: Vector3 = target.body().global_position - body().global_position
		last_mount_bonus = HorseRules.mounted_bonus(HorseRules.closing_speed(mount_velocity, to))
	_mount_mult = 1.0 + last_mount_bonus
	var result: CombatRules.Result = target.receive_attack(self, attack_dir, _hold_at_release)
	_mount_mult = 1.0
	if result == CombatRules.Result.BLOCKED and target.has_shield() and last_mount_bonus > HorseRules.JOLT_BONUS:
		jolted.emit()
	var amount: int = target.last_hit_amount
	if result != CombatRules.Result.MISS:
		gear_worn.emit(&"arma", 1.0)
	if result == CombatRules.Result.HIT or result == CombatRules.Result.GUARD_BROKEN:
		skill_used.emit(&"esgrima", 2.0)
	if result == CombatRules.Result.PARRIED:
		_stagger_time = CombatRules.PARRIED_STAGGER_TIME
		_set_state(State.STAGGER)
	attack_resolved.emit(target, result, amount)


func _kick_hit() -> void:
	var target: Fighter = find_target(CombatRules.BASH_REACH if _bashing else CombatRules.KICK_REACH)
	if target == null:
		return
	var broke: bool = target.receive_kick(self, _bashing)
	if _bashing:
		gear_worn.emit(&"escudo", 2.0)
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
	_since_hurt = 0.0
	health_changed.emit(health, max_health)
	block_dir = -1
	if health <= 0.0:
		downed_by = _incoming
		_set_state(State.DOWN)
		downed.emit()
		return
	_stagger_time = stagger
	_set_state(State.STAGGER)


## Gasto de fôlego vindo de fora (lança abaixada): também segura a recuperação.
func spend_stamina(amount: float) -> void:
	_spend(amount)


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


## Velocidade do golpe: a da arma, mais lenta com braço quebrado.
func _speed() -> float:
	var arm: float = wounds.arm_mult() if wounds != null else 1.0
	return (weapon.speed if weapon != null else 1.0) * (0.5 + 0.5 * arm)


func _windup_time() -> float:
	return CombatRules.WINDUP_TIME / _speed()


func _release_time() -> float:
	return CombatRules.RELEASE_TIME / _speed()


func _recover_time() -> float:
	return CombatRules.RECOVER_TIME / _speed()


## Mesmo lado de uma batalha (os dois com lado marcado e igual)?
func is_ally(other: Fighter) -> bool:
	return other != null and team >= 0 and team == other.team
