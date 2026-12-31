extends RefCounted

# Tabela de ossos em repouso: todos com base identidade (só deslocamentos), de modo
# que a pose é sempre "rotação local" simples e a skin usa posições absolutas.

var names: PackedStringArray = PackedStringArray()
var parents: PackedInt32Array = PackedInt32Array()
var rest_positions: PackedVector3Array = PackedVector3Array()
var _index_by_name: Dictionary = {}


func add_bone(p_name: String, p_parent: int, p_position: Vector3) -> int:
	var index: int = names.size()
	names.append(p_name)
	parents.append(p_parent)
	rest_positions.append(p_position)
	_index_by_name[p_name] = index
	return index


func bone(p_name: String) -> int:
	return int(_index_by_name.get(p_name, -1))


func count() -> int:
	return names.size()


func create_skeleton() -> Skeleton3D:
	var skeleton: Skeleton3D = Skeleton3D.new()
	skeleton.name = "Skeleton"
	for index: int in range(names.size()):
		skeleton.add_bone(names[index])
	for index: int in range(names.size()):
		var parent: int = parents[index]
		skeleton.set_bone_parent(index, parent)
		var parent_position: Vector3 = (
			rest_positions[parent] if parent >= 0 else Vector3.ZERO
		)
		var local_rest: Transform3D = Transform3D(
			Basis.IDENTITY,
			rest_positions[index] - parent_position
		)
		skeleton.set_bone_rest(index, local_rest)
	skeleton.reset_bone_poses()
	return skeleton


func create_skin() -> Skin:
	var skin: Skin = Skin.new()
	for index: int in range(names.size()):
		skin.add_bind(index, Transform3D(Basis.IDENTITY, -rest_positions[index]))
	return skin
