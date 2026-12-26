class_name LandSource
extends RefCounted
## Lets the rules read the real mountain.

func height_at(p: Vector2) -> float:
	return Terrain.height_at(p)

func has_trees(t: Vector2i) -> bool:
	return LandCover.has_trees(t)

func boulders(t: Vector2i) -> bool:
	return LandCover.boulders(t) > 0
