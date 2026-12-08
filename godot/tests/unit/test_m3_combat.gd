extends TestCase
## Testes do M3: regras do combate, lutador, habilidade por uso, pose de
## combate e o duelo de treino com o Mestre Dagan.

const D := CombatRules.Dir
const TRAINING: WeaponData = preload("res://data/weapons/espada_treino.tres")
const IRON: WeaponData = preload("res://data/weapons/espada_curta.tres")
const PLAYER: String = "res://scenes/player/player.tscn"

var _nodes: Array[Node] = []


func before_each() -> void:
	GameState.reset()
	GameState.start_new_game(CharacterOptions.murilo())


func after_each() -> void:
	Engine.time_scale = 1.0
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	GameState.reset()
	await tree.process_frame


## Dois lutadores parados, um de frente para o outro (A olha para +Z).
func _pair(gap: float = 1.2, weapon: WeaponData = TRAINING) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for i: int in 2:
		var body: Node3D = Node3D.new()
		body.position = Vector3(0, 0, gap * i)
		body.rotation.y = 0.0 if i == 0 else PI
		var f: Fighter = Fighter.new()
		f.weapon = weapon
		body.add_child(f)
		tree.root.add_child(body)
		f.set_physics_process(false)
		_nodes.append(body)
		out.append(f)
	out[0].opponents = [out[1]]
	out[1].opponents = [out[0]]
	return out


## Avança o tempo dos dois em passos de 1/60 s.
func _run(fighters: Array[Fighter], seconds: float) -> void:
	var steps: int = int(ceil(seconds * 60.0))
	for i: int in steps:
		for f: Fighter in fighters:
			f.tick(1.0 / 60.0)


func _swing(a: Fighter, dir: int) -> void:
	a.start_attack(dir)
	a.release_attack()


# ---------------------------------------------------------------- regras

func test_direction_from_mouse() -> void:
	check_eq(CombatRules.dir_from_vector(Vector2(1, 0.2)), D.RIGHT, "direita:")
	check_eq(CombatRules.dir_from_vector(Vector2(-1, 0.3)), D.LEFT, "esquerda:")
	check_eq(CombatRules.dir_from_vector(Vector2(0.2, -1)), D.UP, "cima (y negativo na tela):")
	check_eq(CombatRules.dir_from_vector(Vector2(0.1, 1)), D.DOWN, "baixo:")
	check_eq(CombatRules.dir_from_vector(Vector2(0.05, 0.05)), -1, "movimento pequeno não decide:")


func test_block_side_is_mirrored() -> void:
	check_eq(CombatRules.incoming_side(D.LEFT), D.RIGHT, "golpe da esquerda chega pela direita:")
	check_eq(CombatRules.incoming_side(D.RIGHT), D.LEFT, "golpe da direita chega pela esquerda:")
	check_eq(CombatRules.incoming_side(D.UP), D.UP, "de cima continua de cima:")
	check_eq(CombatRules.incoming_side(D.DOWN), D.DOWN, "estocada continua embaixo:")


func test_resolve_block_parry_and_guard_break() -> void:
	var R := CombatRules.Result
	check_eq(CombatRules.resolve(D.LEFT, -1, 1.0, 100.0, 10.0), R.HIT, "sem bloqueio:")
	check_eq(CombatRules.resolve(D.LEFT, D.LEFT, 1.0, 100.0, 10.0), R.HIT, "bloqueio do lado errado:")
	check_eq(CombatRules.resolve(D.LEFT, D.RIGHT, 1.0, 100.0, 10.0), R.BLOCKED, "bloqueio certo e antigo:")
	check_eq(CombatRules.resolve(D.LEFT, D.RIGHT, 0.1, 100.0, 10.0), R.PARRIED, "bloqueio certo na hora:")
	check_eq(CombatRules.resolve(D.LEFT, D.RIGHT, 1.0, 5.0, 10.0), R.GUARD_BROKEN, "sem fôlego para segurar:")
	check(CombatRules.parry_window(100) > CombatRules.parry_window(0), "Esgrima alta aumenta a janela de aparar")


func test_damage_by_type_and_armor() -> void:
	var T := CombatRules.DmgType
	var gambeson: Dictionary = {T.CUT: 0.4, T.PIERCE: 0.2, T.BLUNT: 0.1}
	var bare: int = CombatRules.damage(30.0, T.CUT, {})
	var cut: int = CombatRules.damage(30.0, T.CUT, gambeson)
	var blunt: int = CombatRules.damage(30.0, T.BLUNT, gambeson)
	check_eq(bare, 30, "sem armadura e atributos médios o dano é a base:")
	check(cut < blunt, "gambeson segura mais corte (%d) que impacto (%d)" % [cut, blunt])
	check(CombatRules.damage(30.0, T.CUT, {}, 9) > bare, "força alta bate mais")
	check(CombatRules.damage(30.0, T.CUT, {}, 5, 0, 1.0) > bare, "golpe segurado bate mais")
	check(CombatRules.damage(1.0, T.CUT, {T.CUT: 0.9}) >= 1, "dano mínimo é 1")


func test_weapons_have_types_by_direction() -> void:
	check_eq(TRAINING.type_for(D.LEFT), CombatRules.DmgType.BLUNT, "madeira de lado é impacto:")
	check_eq(TRAINING.type_for(D.DOWN), CombatRules.DmgType.BLUNT, "madeira na estocada é impacto:")
	check_eq(IRON.type_for(D.UP), CombatRules.DmgType.CUT, "ferro de cima corta:")
	check_eq(IRON.type_for(D.DOWN), CombatRules.DmgType.PIERCE, "ferro de baixo perfura:")
	check(IRON.damage_for(D.LEFT) > TRAINING.damage_for(D.LEFT), "ferro machuca mais que madeira")


func test_reach_and_arc() -> void:
	check(CombatRules.in_reach(Vector3.ZERO, Vector3.BACK, Vector3(0, 0, 1.2), 1.6), "na frente e perto acerta")
	check(not CombatRules.in_reach(Vector3.ZERO, Vector3.BACK, Vector3(0, 0, 2.5), 1.6), "longe não acerta")
	check(not CombatRules.in_reach(Vector3.ZERO, Vector3.BACK, Vector3(0, 0, -1.0), 1.6), "atrás não acerta")


# ---------------------------------------------------------------- lutador

func test_unblocked_hit_damages_and_staggers() -> void:
	var p: Array[Fighter] = _pair()
	var results: Array = []
	p[0].attack_resolved.connect(func(_t: Fighter, r: CombatRules.Result, amount: int) -> void: results.append([r, amount]))
	_swing(p[0], D.RIGHT)
	_run(p, 0.75)
	check_eq(results.size(), 1, "um golpe, um resultado:")
	if results.size() == 1:
		check_eq(results[0][0], CombatRules.Result.HIT, "sem bloqueio acerta:")
		check(int(results[0][1]) > 0, "dano informado para quem bateu")
	check(p[1].health < p[1].max_health, "defensor perdeu vida")
	check(p[0].stamina < p[0].max_stamina, "golpe gasta stamina")


func test_correct_block_costs_stamina_not_health() -> void:
	var p: Array[Fighter] = _pair()
	p[1].start_block(CombatRules.incoming_side(D.LEFT))
	_run(p, 0.5)  # bloqueio antigo: não é aparar
	var before: float = p[1].stamina
	_swing(p[0], D.LEFT)
	_run(p, 0.6)
	check_eq(p[1].health, p[1].max_health, "bloqueio certo não perde vida:")
	check(p[1].stamina < before, "bloqueio certo gasta stamina")


func test_wrong_block_side_gets_hit() -> void:
	var p: Array[Fighter] = _pair()
	p[1].start_block(D.LEFT)  # o golpe da esquerda do atacante chega pela DIREITA
	_run(p, 0.5)
	_swing(p[0], D.LEFT)
	_run(p, 0.6)
	check(p[1].health < p[1].max_health, "bloqueio do lado errado leva o golpe")


func test_auto_block_covers_every_side() -> void:
	var p: Array[Fighter] = _pair()
	p[1].auto_block = true
	p[1].start_block(D.UP)  # lado "errado", mas o bloqueio é automático
	_run(p, 0.5)
	_swing(p[0], D.LEFT)
	_run(p, 0.6)
	check_eq(p[1].health, p[1].max_health, "bloqueio automático segura qualquer lado:")
	var player: Player = (load(PLAYER) as PackedScene).instantiate()
	check(player.get_node(^"Fighter").get(&"auto_block"), "o jogador usa bloqueio automático")
	player.free()


func test_timed_block_parries_and_opens_attacker() -> void:
	var p: Array[Fighter] = _pair()
	_swing(p[0], D.UP)
	_run(p, CombatRules.WINDUP_TIME - 0.02)
	p[1].start_block(D.UP)
	_run(p, 0.15)
	check_eq(p[0].state, Fighter.State.STAGGER, "quem foi aparado fica aberto:")
	check_eq(p[1].health, p[1].max_health, "quem aparou não perde vida:")


func test_feint_into_block() -> void:
	var p: Array[Fighter] = _pair()
	p[0].start_attack(D.RIGHT)
	_run(p, 0.1)
	var before: float = p[0].stamina
	check(p[0].start_block(D.UP), "dá para fintar e bloquear")
	check_eq(p[0].state, Fighter.State.BLOCK, "finta vira bloqueio:")
	check(p[0].stamina < before, "finta custa stamina")


func test_kick_breaks_guard() -> void:
	var p: Array[Fighter] = _pair(1.0)
	p[1].start_block(D.UP)
	_run(p, 0.3)
	var broke: Array = []
	p[0].kicked.connect(func(_t: Fighter, b: bool) -> void: broke.append(b))
	check(p[0].kick(), "chute sai")
	_run(p, CombatRules.KICK_TIME)
	check_eq(broke, [true], "chute em quem bloqueia quebra a guarda:")
	check_eq(p[1].state, Fighter.State.STAGGER, "guarda quebrada fica aberta:")


func test_out_of_reach_misses() -> void:
	var p: Array[Fighter] = _pair(4.0)
	var results: Array = []
	p[0].attack_resolved.connect(func(_t: Fighter, r: CombatRules.Result, _a: int) -> void: results.append(r))
	_swing(p[0], D.LEFT)
	_run(p, 0.75)
	check_eq(results, [CombatRules.Result.MISS], "longe demais erra:")
	check_eq(p[1].health, p[1].max_health, "e ninguém se machuca:")


func test_stamina_runs_out_and_comes_back() -> void:
	var p: Array[Fighter] = _pair(4.0)
	p[0].call("_spend", p[0].stamina - (CombatRules.MIN_TO_ACT - 1.0))
	check(not p[0].start_attack(D.LEFT), "sem fôlego não ataca")
	check(not p[0].kick(), "sem fôlego não chuta")
	var low: float = p[0].stamina
	_run(p, 0.3)
	check_eq(p[0].stamina, low, "logo depois de gastar ainda não recupera:")
	_run(p, 2.0)
	check(p[0].stamina > low + 20.0, "depois de um tempo a stamina volta")


func test_health_zero_goes_down() -> void:
	var p: Array[Fighter] = _pair(1.1, IRON)
	var downs: Array = []
	p[1].downed.connect(func() -> void: downs.append(true))
	for i: int in 10:
		if p[1].is_down():
			break
		_swing(p[0], D.LEFT)
		_run(p, 1.2)
	check(p[1].is_down(), "sem vida, cai")
	check_eq(downs.size(), 1, "cai uma vez só:")
	_swing(p[0], D.LEFT)
	_run(p, 1.2)
	check_eq(p[1].health, 0.0, "caído não apanha mais:")


func test_skill_rises_with_use_and_saves() -> void:
	var start: int = GameState.skills[&"esgrima"]
	var gained: int = GameState.train_skill(&"esgrima", 200.0)
	check(gained > 0, "prática sobe a Esgrima")
	check_eq(GameState.skills[&"esgrima"], start + gained, "nível novo:")
	GameState.train_skill(&"esgrima", 1.5)
	var data: Dictionary = GameState.to_dict()
	var level: int = GameState.skills[&"esgrima"]
	var xp: float = GameState.skill_xp[&"esgrima"]
	GameState.from_dict(data, CharacterOptions.murilo())
	check_eq(GameState.skills[&"esgrima"], level, "nível volta do save:")
	check(is_equal_approx(GameState.skill_xp.get(&"esgrima", 0.0), xp), "prática volta do save")
	check_eq(GameState.train_skill(&"nao_existe", 10.0), 0, "habilidade desconhecida não sobe:")


# ---------------------------------------------------------------- jogador e duelo

func test_player_has_combat_rig() -> void:
	var player: Player = (load(PLAYER) as PackedScene).instantiate()
	tree.root.add_child(player)
	_nodes.append(player)
	await tree.process_frame
	check(player.fighter != null and player.fighter.weapon != null, "jogador tem lutador com arma")
	var skel: Skeleton3D = player.get_model().skeleton
	check(skel.get_node_or_null(^"ArmIK") is TwoBoneIK3D, "braço por IK")
	check(skel.get_node_or_null(^"LegIK") is TwoBoneIK3D, "perna do chute por IK")
	var weapon: Node3D = player.get_model().find_child("Weapon", true, false)
	check(weapon != null and not weapon.visible, "arma escondida fora de combate")
	player.push_aim(Vector2(-1.0, 0.0))
	check_eq(player.aim_dir, D.LEFT, "mouse para a esquerda escolhe a esquerda:")
	player.fighter.start_attack(player.aim_dir)
	for i: int in 20:
		await tree.process_frame
	check(weapon.visible, "arma aparece ao atacar")
	var rig: CameraRig = player.get_camera_rig()
	var target: Node3D = Node3D.new()
	tree.root.add_child(target)
	_nodes.append(target)
	player.set_lock_target(target)
	check(rig.lock_target == target, "duelo trava a câmera no adversário")
	player.set_lock_target(null)


func test_duel_with_dagan_runs_and_is_remembered() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60, 2, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -1.0
	tree.root.add_child(floor_body)
	_nodes.append(floor_body)
	var yard: TrainingYard = TrainingYard.new()
	tree.root.add_child(yard)
	_nodes.append(yard)
	var player: Player = (load(PLAYER) as PackedScene).instantiate()
	tree.root.add_child(player)
	_nodes.append(player)
	yard.setup(player)
	player.global_position = yard.dagan.global_position + Vector3(0, 0, 2.0)
	await tree.physics_frame
	check(yard.can_challenge(), "perto do Dagan dá para pedir duelo")
	yard.start_duel()
	check_eq(yard.phase, TrainingYard.Phase.INTRO, "duelo começa pela fala:")
	check(player.frozen, "jogador espera a fala")
	Engine.time_scale = 4.0
	var hits: Array = []
	yard.dagan.fighter.attack_resolved.connect(func(_t: Fighter, r: CombatRules.Result, _a: int) -> void: hits.append(r))
	for i: int in 60 * 2:
		await tree.physics_frame
	check(yard.phase in [TrainingYard.Phase.FIGHT, TrainingYard.Phase.ROUND_END], "depois da fala, luta (fase %d)" % yard.phase)
	check(hits.size() > 0, "o Dagan ataca sozinho")
	# Dagan cai uma vez: o jogador vence (uma rodada só).
	for r: int in TrainingYard.ROUNDS_TO_WIN:
		while yard.phase != TrainingYard.Phase.FIGHT:
			await tree.physics_frame
		check(not player.frozen, "jogador solto na luta")
		yard.dagan.fighter.call("_take", 999.0, 0.1)
		await tree.physics_frame
	for i: int in 60 * 3:
		if yard.phase == TrainingYard.Phase.OUTRO:
			break
		await tree.physics_frame
	check_eq(yard.phase, TrainingYard.Phase.OUTRO, "a queda do Dagan encerra o duelo:")
	check_eq(GameState.get_flag(&"dagan_duelo"), "venceu", "o Dagan lembra o resultado:")
	check_eq(GameState.get_flag(&"dagan_duelos"), 1, "conta os duelos:")
	check(player.lock_target == null, "a câmera solta no fim")
