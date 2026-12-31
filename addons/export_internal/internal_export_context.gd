## Static helpers answering "is this object part of a scene instance?" the way
## the editor sees it. No editor dependency: the edited scene root is passed in,
## so the rules can be checked headlessly.
extends RefCounted


## The root of the scene currently open in the editor, as seen from `node`'s
## tree. Null outside the editor or for nodes that are not in a tree.
static func edited_scene_root(node: Node) -> Node:
	if node == null or not node.is_inside_tree():
		return null
	return node.get_tree().get_edited_scene_root()


## True when `node` belongs to a scene instanced inside `edited_root`: the root
## of the instance or any node below it, nested instances included. Nodes that
## are not under `edited_root` at all, and objects that are not nodes, count as
## "not instanced".
static func is_instanced(node: Node, edited_root: Node) -> bool:
	if node == null or edited_root == null:
		return false
	var current: Node = node
	while current != null:
		if current == edited_root:
			return false
		if current.scene_file_path != "":
			return true
		current = current.get_parent()
	return false
