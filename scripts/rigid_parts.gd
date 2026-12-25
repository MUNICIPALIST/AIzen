class_name RigidParts
extends Resource
## Модель, разрезанная на жёсткие куски: по одному на кость.
## Гибкую модель видеокарта пересчитывает каждый кадр, и когда её память
## занята другими программами, 16 роботов стоили 45 мс. У роботов почти
## всё жёсткое, поэтому куски просто висят на костях и не стоят ничего.
## Файлы .res готовит deploy/bake_rigid.gd.

## Имя узла в исходной модели, кость и сам кусок. Пустая кость — гибкий остаток.
@export var nodes: PackedStringArray = []
@export var bones: PackedStringArray = []
@export var meshes: Array[Mesh] = []


## Заменяет гибкие узлы модели кусками. Имена узлов остаются прежними.
func apply(model: Node3D) -> void:
	# У сервера картинки нет, а модели заменены пустышками.
	if Network.mode == Network.Mode.SERVER:
		return
	for title: String in nodes_once():
		var old := model.find_child(title, true, false) as MeshInstance3D
		if old == null or not old.get_parent() is Skeleton3D:
			continue
		var skeleton: Skeleton3D = old.get_parent()
		var holder := Node3D.new()
		old.name = title + "_soft"
		holder.name = title
		# Куски и так едут за моделью, сглаживать каждый отдельно дорого.
		holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		skeleton.add_child(holder)
		var soft: ArrayMesh = null
		for i in nodes.size():
			if nodes[i] != title:
				continue
			if bones[i].is_empty():
				soft = meshes[i]
				continue
			var place := BoneAttachment3D.new()
			holder.add_child(place)
			place.set_use_external_skeleton(true)
			place.set_external_skeleton(NodePath("../.."))
			place.bone_name = bones[i]
			var part := MeshInstance3D.new()
			part.mesh = meshes[i]
			place.add_child(part)
		if soft:
			old.mesh = soft
			old.reparent(holder)
			old.skeleton = NodePath("../..")
		else:
			old.free()


func nodes_once() -> PackedStringArray:
	var list: PackedStringArray = []
	for title: String in nodes:
		if not list.has(title):
			list.append(title)
	return list
