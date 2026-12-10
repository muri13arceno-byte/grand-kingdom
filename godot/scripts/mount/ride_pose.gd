class_name RidePose
extends SkeletonModifier3D
## Pernas de quem monta (M7): a animação sentada (Driving) põe as coxas para
## frente, como numa cadeira; aqui elas abrem em volta do lombo do cavalo e as
## canelas descem até os estribos. Direções no espaço do modelo (olha para +Z,
## +X = esquerda do personagem). amount 0..1 mistura com a pose da animação.

const THIGH_DIR: Vector3 = Vector3(0.5, -0.66, 0.56)
const CALF_DIR: Vector3 = Vector3(0.08, -0.9, -0.36)
const FOOT_DIR: Vector3 = Vector3(0.12, -0.25, 1.0)
const LEGS: Array[Array] = [
	["thigh_l", "calf_l", "foot_l", "ball_l", 1.0],
	["thigh_r", "calf_r", "foot_r", "ball_r", -1.0],
]

var amount: float = 0.0
var model: Node3D

var _ids: Array[Array] = []


func _process_modification() -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null or model == null or amount <= 0.001:
		return
	if _ids.is_empty():
		for leg: Array in LEGS:
			var ids: Array = []
			for i: int in 4:
				ids.append(skel.find_bone(String(leg[i])))
			ids.append(leg[4])
			_ids.append(ids)
	var to_skel: Basis = skel.global_basis.orthonormalized().inverse() * model.global_basis.orthonormalized()
	for ids: Array in _ids:
		if int(ids[0]) < 0 or int(ids[1]) < 0 or int(ids[2]) < 0:
			continue
		var side: float = ids[4]
		var mirror: Vector3 = Vector3(side, 1.0, 1.0)
		_aim(skel, ids[0], ids[1], to_skel * (THIGH_DIR * mirror).normalized())
		_aim(skel, ids[1], ids[2], to_skel * (CALF_DIR * mirror).normalized())
		if int(ids[3]) >= 0:
			_aim(skel, ids[2], ids[3], to_skel * (FOOT_DIR * mirror).normalized())


## Gira o osso para o filho ficar na direção pedida (espaço do esqueleto).
func _aim(skel: Skeleton3D, bone: int, child: int, want: Vector3) -> void:
	var g: Transform3D = skel.get_bone_global_pose(bone)
	var c: Vector3 = skel.get_bone_global_pose(child).origin
	var cur: Vector3 = c - g.origin
	if cur.length() < 0.0001:
		return
	cur = cur.normalized()
	var target: Vector3 = cur.slerp(want.normalized(), clampf(amount, 0.0, 1.0))
	if cur.dot(target) > 0.99999:
		return
	var q: Quaternion = Quaternion(cur, target)
	var parent: int = skel.get_bone_parent(bone)
	var parent_global: Transform3D = skel.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var new_basis: Basis = Basis(q) * g.basis
	skel.set_bone_pose_rotation(bone, (parent_global.basis.inverse() * new_basis).get_rotation_quaternion())
