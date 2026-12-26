class_name LandSource
extends RefCounted
## Lets the rules read the real mountain. Remembers what stands on each tile,
## since the build tools ask again on every mouse move.

var _cover := {}   ## tile -> 0 bare, 1 trees, 2 boulder

func height_at(p: Vector2) -> float:
	return Terrain.height_at(p)

func has_trees(t: Vector2i) -> bool:
	return _look(t) == 1

func boulders(t: Vector2i) -> bool:
	return _look(t) == 2

func _look(t: Vector2i) -> int:
	if not _cover.has(t):
		_cover[t] = 2 if LandCover.boulders(t) else 1 if LandCover.has_trees(t) else 0
	return _cover[t]
