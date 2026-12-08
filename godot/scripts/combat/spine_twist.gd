class_name SpineTwist
extends SkeletonModifier3D
## Gira o tronco por cima da animação (armar e soltar o golpe).
## yaw: gira em volta do eixo de cima do modelo (+ = vira para a esquerda do
## personagem); pitch: + = inclina para frente. Dividido entre os ossos da coluna.

const BONES: Array[String] = ["spine_01", "spine_02", "spine_03"]

var yaw: float = 0.0
var pitch: float = 0.0
## Nó do modelo (olha para +Z): dá os eixos "cima" e "lado".
var model: Node3D

var _ids: Array[int] = []


func _process_modification() -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null or model == null or (is_zero_approx(yaw) and is_zero_approx(pitch)):
		return
	if _ids.is_empty():
		for b: String in BONES:
			var id: int = skel.find_bone(b)
			if id >= 0:
				_ids.append(id)
	if _ids.is_empty():
		return
	# Eixos do modelo no espaço do esqueleto.
	var to_skel: Basis = skel.global_basis.orthonormalized().inverse() * model.global_basis.orthonormalized()
	var up: Vector3 = (to_skel * Vector3.UP).normalized()
	var side: Vector3 = (to_skel * Vector3.RIGHT).normalized()
	var share: float = 1.0 / _ids.size()
	var rot: Basis = Basis(up, yaw * share) * Basis(side, pitch * share)
	for id: int in _ids:
		var parent: int = skel.get_bone_parent(id)
		var parent_global: Transform3D = skel.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
		var g: Transform3D = skel.get_bone_global_pose(id)
		g.basis = rot * g.basis
		var local: Basis = parent_global.basis.inverse() * g.basis
		skel.set_bone_pose_rotation(id, local.get_rotation_quaternion())
