class_name Horse
extends CharacterBody3D
## Cavalo (M7). Sem cavaleiro fica parado onde foi deixado (pasta, abana o rabo).
## Montado, quem conduz é o Player: chama drive() todo quadro físico com os
## comandos (escolha 1A): W sobe a marcha, S desce e freia (segurado parado dá
## ré), A/D viram as rédeas, Shift a galope esporeia (disparada). A inércia,
## a curva e o fôlego estão em HorseRules.
## O corpo físico olha para +Z (como o modelo); a curva gira o corpo inteiro.

signal gait_changed(gait: int)
signal stamina_changed(stamina: float, max_stamina: float)
## Aviso curto para o HUD (cansou, recusou o galope).
signal notice(text: String)

@export var horse_name: String = "Castanho"

var model: HorseModel
var rider: Node3D = null
## Marcha escolhida (W/S) e a que vale agora (com espora e cansaço).
var selected_gait: int = HorseRules.Gait.HALT
var gait: int = HorseRules.Gait.HALT
## Velocidade para frente (m/s; negativa = ré).
var speed: float = 0.0
var stamina: float = HorseRules.STAMINA_MAX
## Montaria de quem monta (0..100).
var montaria: int = 0
## Quanto virou no último quadro (rad/s, + = esquerda).
var turn_speed: float = 0.0
## M8: cavalo próprio. Velocidade (multiplica a da marcha) e fôlego (divide o gasto).
var speed_mult: float = 1.0
var stamina_mult: float = 1.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _warned_tired: bool = false


func _init() -> void:
	collision_layer = 4  # mesma camada dos NPCs: quem anda a pé esbarra nele
	collision_mask = 1
	floor_snap_length = 0.4
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var b: BoxShape3D = BoxShape3D.new()
	b.size = Vector3(0.8, 1.5, 2.1)
	shape.shape = b
	shape.position = Vector3(0, 0.75, 0)
	add_child(shape)
	model = HorseModel.new()
	model.name = "Model"
	add_child(model)


func is_ridden() -> bool:
	return rider != null


## Para onde o cavalo olha (no chão).
func forward() -> Vector3:
	var f: Vector3 = global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


func gait_label() -> String:
	if speed < -0.05:
		return "ré"
	return HorseRules.gait_name(gait)


## Troca de marcha (W = true, S = false). Retorna a marcha escolhida.
func shift(up: bool) -> int:
	var before: int = selected_gait
	selected_gait = HorseRules.shift_gait(selected_gait, up, stamina)
	if up and selected_gait == before and stamina < HorseRules.TIRED and before >= HorseRules.Gait.TROT:
		notice.emit("%s está cansado e não galopa." % horse_name)
	return selected_gait


## Para de vez (desmontar, cena).
func halt() -> void:
	selected_gait = HorseRules.Gait.HALT
	gait = HorseRules.Gait.HALT
	speed = 0.0
	velocity = Vector3.ZERO


## Um passo físico com os comandos de quem monta.
## steer: -1..1 (+ = direita, como o analógico); back: S segurado; spur: Shift.
func drive(delta: float, steer: float, back: bool, spur: bool) -> void:
	var prev_gait: int = gait
	gait = HorseRules.effective_gait(selected_gait, spur, stamina)
	if gait < selected_gait and selected_gait > HorseRules.Gait.TROT and stamina < HorseRules.TIRED and not _warned_tired:
		_warned_tired = true
		notice.emit("%s cansou: só trota até recuperar o fôlego." % horse_name)
	if stamina > HorseRules.TIRED * 2.0:
		_warned_tired = false
	var target: float = HorseRules.target_speed(gait, montaria) * speed_mult
	if selected_gait == HorseRules.Gait.HALT and back and speed <= 0.05:
		target = -HorseRules.BACK_SPEED
	speed = HorseRules.approach_speed(speed, target, delta, montaria)
	# Vira mais devagar quanto mais rápido; parado vira no lugar, devagar.
	var rate: float = HorseRules.turn_rate(speed, montaria)
	if absf(speed) < 0.2:
		rate *= 0.6
	turn_speed = -steer * rate
	rotate_y(turn_speed * delta)
	var used: int = gait if absf(speed) > 0.1 else HorseRules.Gait.HALT
	var before: float = stamina
	stamina = HorseRules.tick_stamina(stamina, used, delta, montaria)
	if stamina < before:
		stamina = before - (before - stamina) / maxf(stamina_mult, 0.3)
	stamina_changed.emit(stamina, HorseRules.STAMINA_MAX)
	_move(delta)
	if gait != prev_gait:
		gait_changed.emit(gait)


func _move(delta: float) -> void:
	var f: Vector3 = forward()
	velocity.x = f.x * speed
	velocity.z = f.z * speed
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	# Bateu de frente em parede: perde a velocidade.
	if get_slide_collision_count() > 0 and absf(speed) > 1.0:
		var real: float = Vector2(velocity.x, velocity.z).length()
		if real < absf(speed) * 0.5:
			speed = real * signf(speed)
	model.animate(delta, speed, gait, turn_speed)


func _physics_process(delta: float) -> void:
	if rider != null:
		return  # quem monta chama drive()
	# Sozinho: vai parando e descansa.
	if absf(speed) > 0.01 or not is_on_floor():
		speed = HorseRules.approach_speed(speed, 0.0, delta)
		turn_speed = 0.0
		selected_gait = HorseRules.Gait.HALT
		gait = HorseRules.Gait.HALT
		_move(delta)
	else:
		model.animate(delta, 0.0, HorseRules.Gait.HALT)
	if stamina < HorseRules.STAMINA_MAX:
		stamina = HorseRules.tick_stamina(stamina, HorseRules.Gait.HALT, delta)


## Onde o quadril do cavaleiro fica (no mundo).
func seat_global() -> Vector3:
	return model.seat_global()
