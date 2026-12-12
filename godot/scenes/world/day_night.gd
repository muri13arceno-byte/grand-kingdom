class_name DayNight
extends Node3D
## Dia e noite, estações e clima na tela (M6). Faz o relógio do GameState
## andar e desenha o que ele diz: sol e lua, cor do céu, névoa, chuva e neve
## (partículas que seguem a câmera), chão molhado, neve acumulada, grama e
## copas pela estação e as luzes do acampamento acendendo à noite.
## As luzes de fogo e lanterna entram no grupo "night_light" (OmniLight3D com
## meta "base_energy" e, se tremer, "flicker").

const NIGHT_LIGHTS: StringName = &"night_light"

## Altura máxima do sol (graus) por estação.
const SUN_ELEVATION: Dictionary[StringName, float] = {
	&"primavera": 52.0, &"verao": 62.0, &"outono": 44.0, &"inverno": 30.0,
}
const DAY_TOP: Color = Palette.SKY_TOP
const DAY_HORIZON: Color = Palette.SKY_HORIZON
const DUSK_TOP: Color = Color("#5B6FB5")
const DUSK_HORIZON: Color = Color("#F2A65A")
const NIGHT_TOP: Color = Color("#0B1228")
const NIGHT_HORIZON: Color = Color("#26335A")
const GREY_TOP: Color = Color("#8A97A8")
const GREY_HORIZON: Color = Color("#BCC4CE")
const SUN_DAY: Color = Color(1.0, 0.97, 0.9)
const SUN_DUSK: Color = Color(1.0, 0.62, 0.38)
const MOON_COLOR: Color = Color(0.62, 0.7, 1.0)

## Tinta da grama por estação (multiplica a cor).
const TINT_SPRING: Color = Color(1.0, 1.04, 0.95)
const TINT_SUMMER: Color = Color(1.06, 1.0, 0.82)
const TINT_AUTUMN: Color = Color(1.24, 0.92, 0.52)
const TINT_WINTER: Color = Color(0.9, 0.88, 0.82)

## O relógio anda sozinho (as ferramentas de print desligam).
@export var advance_time: bool = true

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky: ProceduralSkyMaterial
var stage: Node3D
var rain: CPUParticles3D
var snow: CPUParticles3D

## Valores suavizados (a troca de clima não pula de uma vez).
var rain_amount: float = 0.0
var snow_amount: float = 0.0
var fog_amount: float = 0.0
var cloud_amount: float = 0.0
var wet_amount: float = 0.0
var snow_cover: float = 0.0
var _snap: bool = true
var _season_key: String = ""
var _time: float = 0.0
## M10: clima do lugar (RegionMood) já misturado, e a chave dele.
var mood: Dictionary = RegionMood.get_mood(&"aldermarch")
var mood_key: StringName = &"aldermarch"


func setup(world: Node3D) -> void:
	stage = world
	sun = world.get_node_or_null(^"Sun") as DirectionalLight3D
	var we: WorldEnvironment = world.get_node_or_null(^"WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		# Cópia própria (com céu próprio): o título usa a mesma cena do palco e não
		# pode herdar a luz/neblina do último quadro de jogo.
		env = we.environment.duplicate(true) as Environment
		we.environment = env
		sky = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = MOON_COLOR
	# Sem sombra: uma segunda luz direcional com sombra deixa o chão quadriculado.
	moon.shadow_enabled = false
	moon.light_energy = 0.0
	moon.visible = false
	add_child(moon)
	rain = _particles("Rain", 3000, Vector3(0.03, 0.9, 0.03), Color(0.82, 0.88, 1.0, 0.5), 17.0, 0.0, 0.9)
	snow = _particles("Snow", 1600, Vector3(0.06, 0.06, 0.06), Color(1, 1, 1, 0.95), 1.6, 0.6, 7.0)
	snap()


## Pula as transições (depois de esperar, dormir ou carregar).
func snap() -> void:
	_snap = true
	refresh(0.0)


## Saindo do jogo (título, criação): o cenário do menu volta sem neve, chuva nem cor de estação.
func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"season_tint", Color.WHITE)
	RenderingServer.global_shader_parameter_set(&"snow_amount", 0.0)
	RenderingServer.global_shader_parameter_set(&"wetness", 0.0)


func _process(delta: float) -> void:
	_time += delta
	if advance_time and not GameState.paused:
		GameState.advance_minutes(delta * Calendar.TIME_SCALE)
	refresh(delta)


func refresh(delta: float) -> void:
	var day: int = GameState.day
	var minute: float = GameState.minute
	var w: Dictionary = Weather.info(GameState.weather())
	var season: StringName = Calendar.season(day)
	var k: float = 1.0 if _snap else 1.0 - exp(-delta * 0.35)
	rain_amount = lerpf(rain_amount, float(w["rain"]), k)
	snow_amount = lerpf(snow_amount, float(w["snow"]), k)
	fog_amount = lerpf(fog_amount, float(w["fog"]), k)
	cloud_amount = lerpf(cloud_amount, float(w["clouds"]), k)
	wet_amount = lerpf(wet_amount, maxf(float(w["wet"]), rain_amount), 1.0 if _snap else 1.0 - exp(-delta * 0.08))
	snow_cover = lerpf(snow_cover, snow_cover_target(day, GameState.weather()), 1.0 if _snap else 1.0 - exp(-delta * 0.05))
	var target_key: StringName = RegionMood.key_now()
	var target: Dictionary = RegionMood.get_mood(target_key)
	mood = target if _snap else RegionMood.blend(mood, target, 1.0 - exp(-delta * 0.6))
	mood_key = target_key
	_snap = false
	var light: float = Calendar.daylight(minute, day)
	var dusk: float = Calendar.dusk(minute, day)
	_apply_sun(minute, day, season, light, dusk)
	_apply_sky(light, dusk)
	_apply_lights(light)
	_apply_particles(light)
	var t: float = float(Calendar.day_of_season(day) - 1) / float(maxi(Calendar.DAYS_PER_SEASON - 1, 1))
	RenderingServer.global_shader_parameter_set(&"season_tint", season_tint(season, t))
	RenderingServer.global_shader_parameter_set(&"snow_amount", snow_cover)
	RenderingServer.global_shader_parameter_set(&"wetness", wet_amount)
	var key: String = "%s|%d" % [season, Calendar.day_of_season(day)]
	if key != _season_key and stage != null and stage.has_method(&"apply_season"):
		_season_key = key
		stage.call(&"apply_season", season, t)


## Neve no chão: no inverno fica um pouco sempre; nevando, cobre tudo.
static func snow_cover_target(day: int, weather: StringName) -> float:
	if Calendar.season(day) != &"inverno":
		return 0.0
	var ramp: float = clampf(Calendar.day_of_season(day) * 0.3, 0.0, 1.0)
	return (1.0 if weather == &"neve" else 0.55) * ramp


static func season_tint(season: StringName, t: float) -> Color:
	match season:
		&"primavera": return TINT_SPRING
		&"verao": return TINT_SUMMER
		&"outono": return Color.WHITE.lerp(TINT_AUTUMN, 0.3 + t * 0.6)
	return TINT_WINTER


func _apply_sun(minute: float, day: int, season: StringName, light: float, dusk: float) -> void:
	if sun == null:
		return
	var height: float = Calendar.sun_height(minute, day)
	var elev: float = deg_to_rad(maxf(height, 0.03) * SUN_ELEVATION[season])
	var side: float = Calendar.sun_side(minute, day) * PI * 0.5 - 0.4
	var dir: Vector3 = Vector3(-sin(side) * cos(elev), sin(elev), cos(side) * cos(elev))
	sun.global_transform.basis = Basis.looking_at(-dir, Vector3.UP)
	var energy: float = 1.2 * light * (1.0 - cloud_amount * 0.6) * float(mood["sun"])
	sun.light_energy = energy
	sun.visible = energy > 0.01
	sun.light_color = SUN_DAY.lerp(SUN_DUSK, dusk * (1.0 - cloud_amount)) * (mood["sun_tint"] as Color)
	# Lua: do lado oposto, fraca e azulada.
	var moon_e: float = 0.34 * (1.0 - light) * (1.0 - cloud_amount * 0.55)
	moon.light_energy = moon_e
	moon.visible = moon_e > 0.01
	var mdir: Vector3 = Vector3(0.35, 0.72, -0.6).normalized()
	moon.global_transform.basis = Basis.looking_at(-mdir, Vector3.UP)


func _apply_sky(light: float, dusk: float) -> void:
	var grey: float = cloud_amount * 0.85
	var top: Color = NIGHT_TOP.lerp(DAY_TOP, light)
	var hor: Color = NIGHT_HORIZON.lerp(DAY_HORIZON, light)
	top = top.lerp(DUSK_TOP, dusk * 0.6 * (1.0 - grey))
	hor = hor.lerp(DUSK_HORIZON, dusk * 0.85 * (1.0 - grey))
	top = top.lerp(GREY_TOP * lerpf(0.25, 1.0, light), grey)
	hor = hor.lerp(GREY_HORIZON * lerpf(0.25, 1.0, light), grey)
	if sky != null:
		sky.sky_top_color = top
		sky.sky_horizon_color = hor
		sky.ground_horizon_color = hor
	if env == null:
		return
	env.ambient_light_energy = lerpf(0.32, 0.7, light) * float(mood["ambient"])
	env.ambient_light_color = Color(0.45, 0.52, 0.85).lerp(Color(0.85, 0.85, 0.95), light)
	var fog_day: Color = Palette.FOG_LILAC.lerp(Color(0.74, 0.76, 0.8), grey)
	# M10: a cor e a densidade da neblina puxam para o jeito do lugar (de noite, escurece junto).
	fog_day = fog_day.lerp(mood["tint"] as Color, float(mood["mix"]))
	var fog_night: Color = Color(0.16, 0.2, 0.34).lerp((mood["tint"] as Color) * 0.25, float(mood["mix"]) * 0.5)
	env.fog_light_color = fog_night.lerp(fog_day, light).lerp(DUSK_HORIZON, dusk * 0.35 * (1.0 - grey))
	env.fog_density = 0.004 + fog_amount * 0.024 + rain_amount * 0.004 + snow_amount * 0.006 + float(mood["fog"])
	env.fog_height = float(mood["floor"])
	env.fog_height_density = float(mood["height"])
	env.adjustment_saturation = lerpf(0.8, 1.05, light) * (1.0 - grey * 0.12) * float(mood["sat"])


func _apply_lights(light: float) -> void:
	var night: float = 1.0 - smoothstep(0.15, 0.7, light)
	for n: Node in get_tree().get_nodes_in_group(NIGHT_LIGHTS):
		var l: OmniLight3D = n as OmniLight3D
		if l == null:
			continue
		var base: float = float(l.get_meta(&"base_energy", 1.0))
		var e: float = base * maxf(night, float(l.get_meta(&"day_energy", 0.0)))
		if l.get_meta(&"flicker", false):
			e *= 0.88 + 0.12 * sin(_time * 11.0 + l.get_instance_id() % 7) * sin(_time * 4.3)
		l.light_energy = e
		l.visible = e > 0.02


func _apply_particles(light: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var at: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	for p: CPUParticles3D in [rain, snow]:
		p.global_position = at + Vector3(0, 9.0, 0)
	# Sempre emitindo (já cheio ao começar a chover); a quantidade é o que muda.
	rain.visible = rain_amount > 0.05
	_fade(rain, rain_amount, light)
	snow.visible = snow_amount > 0.05
	_fade(snow, snow_amount, light)


## Chuva e neve fracas ou fortes: mesma quantidade, mais ou menos visíveis.
## De noite as gotas e os flocos escurecem junto (o material não recebe luz).
func _fade(p: CPUParticles3D, amount: float, light: float) -> void:
	var mat: StandardMaterial3D = (p.mesh as PrimitiveMesh).material as StandardMaterial3D
	var base: Color = p.get_meta(&"base_color")
	var dim: float = lerpf(0.3, 1.0, light)
	mat.albedo_color = Color(base.r * dim, base.g * dim, base.b * dim, base.a * clampf(amount, 0.0, 1.0))


func _particles(node_name: String, count: int, size: Vector3, color: Color, speed: float,
		turbulence: float, life: float) -> CPUParticles3D:
	# CPUParticles: funciona igual em qualquer placa (e no renderizador por software dos prints).
	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = node_name
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.emitting = true
	p.visible = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18, 1, 18)
	p.direction = Vector3(0.08, -1, 0.04)
	p.spread = 3.0 if turbulence <= 0.0 else 25.0
	p.initial_velocity_min = speed * 0.85
	p.initial_velocity_max = speed * 1.15
	p.gravity = Vector3(turbulence * 0.6, -speed * 0.2, 0)
	# Gota: traço fino; floco: bolinha (um quad quadrado vira um quadrado branco de perto).
	var mesh: PrimitiveMesh
	if size.y > size.x * 2.0:
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(size.x, size.y)
		mesh = quad
	else:
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = size.x * 0.5
		ball.height = size.x
		ball.radial_segments = 6
		ball.rings = 3
		mesh = ball
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	if mesh is QuadMesh:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.billboard_keep_scale = true
	# Depois do contorno de tela (que redesenha a cena sem o que é transparente).
	mat.render_priority = 10
	mesh.material = mat
	p.mesh = mesh
	p.set_meta(&"base_color", color)
	add_child(p)
	return p
