class_name ClothBuilder
extends RefCounted
## Gera roupas que acompanham o esqueleto, sem modelar nada fora do jogo.
## - shell(): "casca" do corpo, inflada pela normal e recortada por osso.
##   Usa os mesmos pesos do corpo, então deforma junto em qualquer animação.
## - skirt(): saia/barra da túnica (cone com pesos de quadril e coxas).
## - blob(): peça simples (capuz caído, cobertor) presa a um osso.
## Todas as posições estão no espaço do esqueleto em pose de descanso
## (o mesmo da malha do corpo).

## Fim de cada osso (para medir "t", de 0 no começo a 1 no fim do osso).
const SEGMENT_END: Dictionary[String, String] = {
	"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01",
	"neck_01": "Head",
	"clavicle_l": "upperarm_l", "upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l",
	"clavicle_r": "upperarm_r", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r",
	"thigh_l": "calf_l", "calf_l": "foot_l", "foot_l": "ball_l",
	"thigh_r": "calf_r", "calf_r": "foot_r", "foot_r": "ball_r",
}


## Região do corpo coberta por uma peça.
## bones: nome do osso -> Vector2(t mínimo, t máximo) ao longo do osso.
## y_range: limite extra de altura (x = mínimo, y = máximo), opcional.
class Region:
	var bones: Dictionary[String, Vector2] = {}
	var y_range: Vector2 = Vector2(-INF, INF)
	## Só vértices com z abaixo disto (ex.: peça só nas costas). INF = sem limite.
	var z_max: float = INF

	func _init(b: Dictionary[String, Vector2], y: Vector2 = Vector2(-INF, INF)) -> void:
		bones = b
		y_range = y


## Dados do corpo lidos uma vez e reaproveitados por todas as peças.
class Body:
	var mesh_instance: MeshInstance3D
	var skeleton: Skeleton3D
	var arrays: Array
	var weights_per_vertex: int
	var bind_to_bone: PackedInt32Array = PackedInt32Array()
	var bone_to_bind: Dictionary[int, int] = {}
	var primary_bone: PackedInt32Array = PackedInt32Array()
	var flags: int

	func _init(mi: MeshInstance3D, skel: Skeleton3D) -> void:
		mesh_instance = mi
		skeleton = skel
		arrays = mi.mesh.surface_get_arrays(0)
		for custom: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arrays[custom] = null  # canais extras do glTF que não usamos (o corpo feminino traz)
		flags = mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		weights_per_vertex = bones.size() / verts.size()
		var skin: Skin = mi.skin
		for i: int in skin.get_bind_count():
			var bone: int = skin.get_bind_bone(i)
			if bone < 0:
				bone = skel.find_bone(skin.get_bind_name(i))
			bind_to_bone.append(bone)
			bone_to_bind[bone] = i
		primary_bone.resize(verts.size())
		for v: int in verts.size():
			var best: int = 0
			var best_w: float = -1.0
			for k: int in weights_per_vertex:
				var w: float = weights[v * weights_per_vertex + k]
				if w > best_w:
					best_w = w
					best = bones[v * weights_per_vertex + k]
			primary_bone[v] = bind_to_bone[best]

	## Afina o corpo: puxa cada vértice na direção do eixo dos ossos.
	## factors: nome do osso -> fator (1 = igual, 0.85 = 15% mais fino).
	## Mistura pelos pesos de pele, então as juntas não ficam com degrau.
	func slim(factors: Dictionary[String, float]) -> void:
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var seg_a: Dictionary[int, Vector3] = {}
		var seg_b: Dictionary[int, Vector3] = {}
		for bind: int in bind_to_bone.size():
			var bone: int = bind_to_bone[bind]
			var bname: String = skeleton.get_bone_name(bone)
			seg_a[bind] = rest_pos(bname)
			seg_b[bind] = rest_pos(SEGMENT_END[bname]) if SEGMENT_END.has(bname) else seg_a[bind]
		for v: int in verts.size():
			var p: Vector3 = verts[v]
			var q: Vector3 = Vector3.ZERO
			var k: float = 0.0
			var total: float = 0.0
			for j: int in weights_per_vertex:
				var w: float = weights[v * weights_per_vertex + j]
				if w <= 0.0:
					continue
				var bind: int = bones[v * weights_per_vertex + j]
				var a: Vector3 = seg_a[bind]
				var ab: Vector3 = seg_b[bind] - a
				var t: float = 0.0
				if ab.length_squared() > 1e-6:
					t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				q += (a + ab * t) * w
				k += factors.get(skeleton.get_bone_name(bind_to_bone[bind]), 1.0) * w
				total += w
			if total <= 0.0:
				continue
			q /= total
			k /= total
			verts[v] = q + (p - q) * k
		arrays[Mesh.ARRAY_VERTEX] = verts
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh_instance.mesh = mesh

	## Esconde do corpo os triângulos cobertos por uma peça (ex.: coxa debaixo
	## da túnica), para a pele não atravessar a roupa nos movimentos.
	## Só mexe na malha visível; os dados usados para gerar roupas ficam inteiros.
	func hide_under(region: Region) -> void:
		var inside: PackedByteArray = ClothBuilder.select(self, region)
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept: PackedInt32Array = PackedInt32Array()
		for tri: int in index.size() / 3:
			var a: int = index[tri * 3]
			var b: int = index[tri * 3 + 1]
			var c: int = index[tri * 3 + 2]
			if inside[a] == 1 and inside[b] == 1 and inside[c] == 1:
				continue
			kept.append_array(PackedInt32Array([a, b, c]))
		var visible: Array = arrays.duplicate()
		visible[Mesh.ARRAY_INDEX] = kept
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, visible, [], {}, flags)
		mesh_instance.mesh = mesh

	## Peso de um osso num vértice (0 a 1).
	func weight_of(v: int, bone: int) -> float:
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var w: float = 0.0
		for j: int in weights_per_vertex:
			if bind_to_bone[bones[v * weights_per_vertex + j]] == bone:
				w += weights[v * weights_per_vertex + j]
		return w

	## Deforma os vértices com f(posição, peso da cabeça) -> nova posição.
	func deform(f: Callable) -> void:
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var head: int = skeleton.find_bone("Head")
		for v: int in verts.size():
			verts[v] = f.call(verts[v], weight_of(v, head))
		arrays[Mesh.ARRAY_VERTEX] = verts
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh_instance.mesh = mesh

	## Pinta a pele por vértice com f(posição, peso da cabeça) -> cor que
	## multiplica a cor do material (ex.: barba por fazer).
	func paint(f: Callable) -> void:
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = PackedColorArray()
		colors.resize(verts.size())
		var head: int = skeleton.find_bone("Head")
		for v: int in verts.size():
			colors[v] = f.call(verts[v], weight_of(v, head))
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh_instance.mesh = mesh

	## Ponto da pele do rosto mais à frente perto de (x, y), com a normal.
	## Serve para colar marcas (sardas, cicatriz, pinta) na cara.
	func face_point(x: float, y: float, radius: float = 0.012) -> Array[Vector3]:
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var head: int = skeleton.find_bone("Head")
		var best: int = -1
		for v: int in verts.size():
			var p: Vector3 = verts[v]
			if absf(p.x - x) > radius or absf(p.y - y) > radius:
				continue
			if best >= 0 and p.z <= verts[best].z:
				continue
			if weight_of(v, head) > 0.5:
				best = v
		if best < 0:
			return [Vector3(x, y, 0.1), Vector3.BACK]
		return [verts[best], normals[best]]

	func bind_of(bone_name: String) -> int:
		return bone_to_bind.get(skeleton.find_bone(bone_name), 0)

	func rest_pos(bone_name: String) -> Vector3:
		return skeleton.get_bone_global_rest(skeleton.find_bone(bone_name)).origin


static func _t_along(body: Body, bone_name: String, p: Vector3) -> float:
	if not SEGMENT_END.has(bone_name):
		return 0.5
	var a: Vector3 = body.rest_pos(bone_name)
	var b: Vector3 = body.rest_pos(SEGMENT_END[bone_name])
	var ab: Vector3 = b - a
	return clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)


## Vértices do corpo dentro da região.
static func select(body: Body, region: Region) -> PackedByteArray:
	var verts: PackedVector3Array = body.arrays[Mesh.ARRAY_VERTEX]
	var inside: PackedByteArray = PackedByteArray()
	inside.resize(verts.size())
	var names: Dictionary[int, String] = {}
	for n: String in region.bones:
		names[body.skeleton.find_bone(n)] = n
	for v: int in verts.size():
		var p: Vector3 = verts[v]
		var bone: int = body.primary_bone[v]
		if not names.has(bone) or p.y < region.y_range.x or p.y > region.y_range.y or p.z > region.z_max:
			continue
		var n: String = names[bone]
		var t: float = _t_along(body, n, p)
		var r: Vector2 = region.bones[n]
		if t >= r.x and t <= r.y:
			inside[v] = 1
	return inside


## Casca do corpo inflada `offset` metros pela normal.
## tint(p, t_info) opcional: Callable(Vector3, int) -> Color para remendos.
static func shell(body: Body, region: Region, offset: float, tint: Callable = Callable()) -> ArrayMesh:
	var inside: PackedByteArray = select(body, region)
	var verts: PackedVector3Array = body.arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = body.arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = body.arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = body.arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = body.arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = body.arrays[Mesh.ARRAY_INDEX]
	var remap: PackedInt32Array = PackedInt32Array()
	remap.resize(verts.size())
	remap.fill(-1)
	var out_v: PackedVector3Array = PackedVector3Array()
	var out_n: PackedVector3Array = PackedVector3Array()
	var out_uv: PackedVector2Array = PackedVector2Array()
	var out_b: PackedInt32Array = PackedInt32Array()
	var out_w: PackedFloat32Array = PackedFloat32Array()
	var out_c: PackedColorArray = PackedColorArray()
	var out_i: PackedInt32Array = PackedInt32Array()
	var wpv: int = body.weights_per_vertex
	for tri: int in index.size() / 3:
		var a: int = index[tri * 3]
		var b: int = index[tri * 3 + 1]
		var c: int = index[tri * 3 + 2]
		if inside[a] == 0 or inside[b] == 0 or inside[c] == 0:
			continue
		for v: int in [a, b, c]:
			if remap[v] < 0:
				remap[v] = out_v.size()
				out_v.append(verts[v] + normals[v] * offset)
				out_n.append(normals[v])
				out_uv.append(uvs[v] if uvs.size() > v else Vector2.ZERO)
				for k: int in wpv:
					out_b.append(bones[v * wpv + k])
					out_w.append(weights[v * wpv + k])
				out_c.append(tint.call(verts[v], body.primary_bone[v]) if tint.is_valid() else Color.WHITE)
			out_i.append(remap[v])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = out_v
	arr[Mesh.ARRAY_NORMAL] = out_n
	arr[Mesh.ARRAY_TEX_UV] = out_uv
	arr[Mesh.ARRAY_BONES] = out_b
	arr[Mesh.ARRAY_WEIGHTS] = out_w
	arr[Mesh.ARRAY_COLOR] = out_c
	arr[Mesh.ARRAY_INDEX] = out_i
	var mesh: ArrayMesh = ArrayMesh.new()
	if out_i.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, body.flags)
	return mesh


## Largura do corpo numa altura: (meio x, raio x, frente z, costas z).
static func cross_section(body: Body, y: float, max_x: float) -> Vector4:
	var verts: PackedVector3Array = body.arrays[Mesh.ARRAY_VERTEX]
	var rx: float = 0.0
	var zf: float = -INF
	var zb: float = INF
	for p: Vector3 in verts:
		if absf(p.y - y) < 0.02 and absf(p.x) < max_x:
			rx = maxf(rx, absf(p.x))
			zf = maxf(zf, p.z)
			zb = minf(zb, p.z)
	return Vector4(0.0, rx, zf, zb)


## Barra da túnica: cone elíptico do quadril até a coxa.
## Com bulge > 0 e pouca altura vira um anel arredondado (cinto de corda).
## Em cima segue a pélvis; embaixo divide o peso entre as duas coxas.
static func skirt(body: Body, y_top: float, y_hem: float, flare: float, offset: float,
		bulge: float = 0.0, thigh_share: float = 0.9) -> ArrayMesh:
	var top: Vector4 = cross_section(body, y_top, 0.3)
	var pelvis: int = body.bind_of("pelvis")
	var thigh_l: int = body.bind_of("thigh_l")
	var thigh_r: int = body.bind_of("thigh_r")
	var left_sign: float = signf(body.rest_pos("thigh_l").x)
	var rx0: float = top.y + offset
	var cz: float = (top.z + top.w) * 0.5
	var rz0: float = (top.z - top.w) * 0.5 + offset
	var seg: int = 40
	var rings: int = 6
	var st: SurfaceTool = SurfaceTool.new()
	st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in rings + 1:
		var t: float = float(j) / rings
		var y: float = lerpf(y_top, y_hem, t)
		var grow: float = 1.0 + (flare - 1.0) * sqrt(t)
		grow += bulge * sin(t * PI) / maxf(rx0, 0.01)
		var wt: float = thigh_share * t
		for i: int in seg + 1:
			var a: float = TAU * i / seg
			var x: float = cos(a) * rx0 * grow
			var z: float = cz + sin(a) * rz0 * grow
			var s: float = clampf(0.5 + x * left_sign / (rx0 * 1.2), 0.0, 1.0)
			st.set_uv(Vector2(float(i) / seg, t))
			st.set_color(Color.WHITE)
			st.set_bones(PackedInt32Array([pelvis, thigh_l, thigh_r, pelvis]))
			st.set_weights(PackedFloat32Array([1.0 - wt, wt * s, wt * (1.0 - s), 0.0]))
			st.add_vertex(Vector3(x, y, z))
	for j: int in rings:
		for i: int in seg:
			var a0: int = j * (seg + 1) + i
			var b0: int = a0 + seg + 1
			# Ordem que deixa a normal para fora (horário no Godot).
			st.add_index(a0)
			st.add_index(a0 + 1)
			st.add_index(b0)
			st.add_index(a0 + 1)
			st.add_index(b0 + 1)
			st.add_index(b0)
	st.generate_normals()
	return st.commit()


## Elipsoide preso a um osso só (capuz caído nas costas, cobertor enrolado).
static func blob(body: Body, bone_name: String, center: Vector3, radii: Vector3, basis: Basis = Basis.IDENTITY) -> ArrayMesh:
	var bind: int = body.bind_of(bone_name)
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	var src: Array = sphere.surface_get_arrays(0)
	var st: SurfaceTool = SurfaceTool.new()
	st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	for k: int in sv.size():
		st.set_normal((basis * (sn[k] / radii)).normalized())
		st.set_color(Color.WHITE)
		st.set_bones(PackedInt32Array([bind, 0, 0, 0]))
		st.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		st.add_vertex(center + basis * (sv[k] * radii))
	for i: int in src[Mesh.ARRAY_INDEX]:
		st.add_index(i)
	return st.commit()


## Cria o MeshInstance3D da peça, ligado ao esqueleto e à pele do corpo.
static func attach(body: Body, mesh: ArrayMesh, piece_name: String, material: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = piece_name
	mi.mesh = mesh
	mi.skin = body.mesh_instance.skin
	body.skeleton.add_child(mi)
	mi.skeleton = mi.get_path_to(body.skeleton)
	mi.material_override = material
	return mi
