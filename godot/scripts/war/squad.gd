class_name Squad
extends RefCounted
## Esquadrão (M9): um grupo do mesmo tipo (infantaria, arqueiros, cavalaria,
## aríete) que anda junto atrás de um líder. Só o esquadrão decide para onde ir
## e quem atacar; cada soldado só procura o seu lugar na formação (ou o inimigo
## que o esquadrão mandou pegar). Isso tira quase todo o trabalho da conta de
## caminho e de alvo de cada um.
## O "âncora" é o ponto do líder: o meio da primeira fileira.

signal routed(squad: Squad)

var id: StringName = &""
var label: String = ""
## 0 = Valdória (você), 1 = Graumark.
var side: int = 0
var kind: int = WarRules.Kind.INFANTARIA
var formation: int = WarRules.Formation.LINHA
var order: int = WarRules.Order.SEGURAR
var members: Array = []
## Ponto e frente do esquadrão (no chão).
var anchor: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3.FORWARD
## Onde segurar (ordem Segurar/Avançar/Recuar) e para onde olhar.
var hold_point: Vector3 = Vector3.ZERO
var hold_facing: Vector3 = Vector3.FORWARD
## Onde o esquadrão começou (Recuar volta para lá).
var home: Vector3 = Vector3.ZERO
var target: Squad = null
var morale: float = WarRules.MORALE_START
var is_routed: bool = false
## Arqueiros: atirar à vontade (tecla 7) ou segurar o fogo.
var fire_at_will: bool = true
## Perto o bastante do alvo para cada um lutar por si.
var engaged: bool = false
## Quem é da sua lança (a tecla F4 e o "Seguir você").
var is_player_band: bool = false
## Cerco: soldados que ficam na muralha (não andam com a formação).
var on_wall: bool = false
var size_at_start: int = 0
var lost: int = 0
## Oficial que manda no esquadrão (manda quem tem a patente mais alta e mais
## mérito: se você supera o oficial, o esquadrão ouve você).
var officer: String = ""
var officer_rank: int = -1
var officer_merit: int = 0
var _leader: Node3D = null

const ENGAGE_DIST: float = 9.0
const RETARGET: float = 1.0
var _retarget: float = 0.0


func _init(squad_id: StringName = &"", text: String = "", squad_side: int = 0, squad_kind: int = WarRules.Kind.INFANTARIA) -> void:
	id = squad_id
	label = text
	side = squad_side
	kind = squad_kind
	if kind == WarRules.Kind.CAVALARIA:
		formation = WarRules.Formation.CUNHA
	elif kind == WarRules.Kind.ARIETE:
		formation = WarRules.Formation.COLUNA


func mounted() -> bool:
	return kind == WarRules.Kind.CAVALARIA


## Quem ainda luta (não caiu nem fugiu do campo).
func alive() -> Array:
	var out: Array = []
	for m: Variant in members:
		if is_instance_valid(m) and m.is_fighting():
			out.append(m)
	return out


func alive_count() -> int:
	var n: int = 0
	for m: Variant in members:
		if is_instance_valid(m) and m.is_fighting():
			n += 1
	return n


func is_out() -> bool:
	return is_routed or alive_count() == 0


## O líder: o primeiro de pé. Se cai, o próximo assume (e a moral sente).
func leader() -> Node3D:
	if _leader != null and is_instance_valid(_leader) and _leader.is_fighting():
		return _leader
	var had: bool = _leader != null
	_leader = null
	for m: Variant in members:
		if is_instance_valid(m) and m.is_fighting():
			_leader = m
			break
	if had and _leader != null:
		morale = maxf(morale - WarRules.LEADER_LOSS, 0.0)
	return _leader


## Centro de quem está de pé (para o inimigo mirar e para a moral).
func center() -> Vector3:
	var c: Vector3 = Vector3.ZERO
	var n: int = 0
	for m: Variant in members:
		if is_instance_valid(m) and m.is_fighting():
			c += (m as Node3D).global_position
			n += 1
	return c / float(n) if n > 0 else anchor


## Ponto do lugar do i-ésimo de pé na formação (no mundo).
func slot_world(index: int, count: int) -> Vector3:
	var o: Vector2 = WarRules.slot_offset(formation, index, count, mounted())
	var right: Vector3 = Vector3(-facing.z, 0.0, facing.x)
	return anchor + right * o.x - facing * o.y


## Põe o esquadrão parado num lugar (começo da batalha).
func place(at: Vector3, face: Vector3) -> void:
	anchor = at
	facing = Vector3(face.x, 0.0, face.z).normalized()
	hold_point = at
	hold_facing = facing
	home = at


func set_order(o: int, point: Vector3 = Vector3.INF, face: Vector3 = Vector3.ZERO) -> void:
	order = o
	if point != Vector3.INF:
		hold_point = Vector3(point.x, 0.0, point.z)
	if face.length_squared() > 0.001:
		hold_facing = Vector3(face.x, 0.0, face.z).normalized()
	match o:
		WarRules.Order.AVANCAR:
			hold_point = Vector3(anchor.x, 0.0, anchor.z) + facing * 20.0
			hold_facing = facing
		WarRules.Order.RECUAR:
			hold_point = home
		WarRules.Order.CARREGAR:
			_retarget = 0.0
	engaged = false


func cycle_formation() -> int:
	formation = WarRules.next_formation(kind, formation)
	return formation


## Perdeu `n` homens agora (presence 0..1 = você perto).
func on_losses(n: int, presence: float = 0.0) -> void:
	if n <= 0:
		return
	lost += n
	morale = WarRules.morale_after_loss(morale, maxi(size_at_start, 1), n, presence)


## Um passo do esquadrão: escolhe alvo, mexe o âncora e vê se foge.
## enemies: esquadrões do outro lado. follow: onde você está (Seguir).
func tick(delta: float, enemies: Array, follow: Vector3, follow_facing: Vector3) -> void:
	if is_routed:
		return
	if alive_count() == 0:
		return
	if WarRules.routs(morale):
		is_routed = true
		engaged = false
		routed.emit(self)
		return
	# Fora da carga, o alvo é o inimigo mais perto (arqueiros miram nele).
	if order != WarRules.Order.CARREGAR:
		_retarget -= delta
		if target == null or target.is_out() or _retarget <= 0.0:
			_retarget = RETARGET
			target = nearest_enemy(enemies)
	if on_wall:
		return
	leader()
	var goal: Vector3 = hold_point
	var goal_facing: Vector3 = hold_facing
	var charging: bool = false
	match order:
		WarRules.Order.SEGUIR:
			goal = Vector3(follow.x, 0.0, follow.z) - follow_facing * 4.0
			goal_facing = follow_facing
		WarRules.Order.CARREGAR:
			_retarget -= delta
			if target == null or target.is_out() or _retarget <= 0.0:
				_retarget = RETARGET
				target = nearest_enemy(enemies)
			if target != null:
				var tc: Vector3 = target.center()
				var to: Vector3 = Vector3(tc.x - anchor.x, 0.0, tc.z - anchor.z)
				goal = tc
				if to.length() > 0.5:
					goal_facing = to.normalized()
				charging = to.length() < 30.0
				engaged = to.length() < ENGAGE_DIST + WarRules.front_width(formation, alive_count(), mounted()) * 0.25
			else:
				goal = anchor
	# Arqueiros parados viram para o inimigo mais perto (para atirar).
	if kind == WarRules.Kind.ARQUEIROS and order != WarRules.Order.CARREGAR and target != null:
		if anchor.distance_to(target.center()) < WarRules.BOW_RANGE * 1.2:
			var to2: Vector3 = target.center() - anchor
			to2.y = 0.0
			if to2.length() > 1.0:
				goal_facing = to2.normalized()
	var flat: Vector3 = Vector3(goal.x - anchor.x, 0.0, goal.z - anchor.z)
	var dist: float = flat.length()
	var speed: float = WarRules.march_speed(formation, kind, charging)
	# O âncora espera quem ficou para trás (a formação não se desfaz andando).
	speed *= clampf(1.25 - lag() / 6.0, 0.35, 1.0)
	if engaged and kind != WarRules.Kind.CAVALARIA:
		speed = 0.0
	if dist > 0.25:
		anchor += flat / dist * minf(speed * delta, dist)
	turn_toward(goal_facing, delta)


## Gira a frente do esquadrão para `dir` (no chão), no máximo ~115°/s.
func turn_toward(dir: Vector3, delta: float) -> void:
	var want: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if want.length_squared() < 0.0001:
		return
	want = want.normalized()
	var ang: float = facing.signed_angle_to(want, Vector3.UP)
	var step: float = clampf(ang, -2.0 * delta, 2.0 * delta)
	facing = facing.rotated(Vector3.UP, step)
	facing.y = 0.0
	facing = facing.normalized() if facing.length_squared() > 0.0001 else want


## Quão atrasados estão os soldados em relação ao lugar (m, média).
func lag() -> float:
	var list: Array = alive()
	if list.is_empty():
		return 0.0
	var total: float = 0.0
	for i: int in list.size():
		var m: Node3D = list[i]
		var want: Vector3 = slot_world(i, list.size())
		total += Vector2(m.global_position.x - want.x, m.global_position.z - want.z).length()
	return total / float(list.size())


func nearest_enemy(enemies: Array) -> Squad:
	var best: Squad = null
	var best_d: float = INF
	for e: Variant in enemies:
		var s: Squad = e as Squad
		if s == null or s.is_out():
			continue
		var d: float = anchor.distance_to(s.center())
		# Cavalaria prefere arqueiros (alvo mole); todo mundo evita perseguir quem foge.
		if kind == WarRules.Kind.CAVALARIA and s.kind == WarRules.Kind.ARQUEIROS:
			d *= 0.6
		if d < best_d:
			best_d = d
			best = s
	return best
