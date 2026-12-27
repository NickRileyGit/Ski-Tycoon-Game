class_name FakeTerrain
extends RefCounted
## A small mountain for testing the rules without the real map.

func height_at(p: Vector2) -> float:
	var f := maxf(0.0, 1.0 - p.y / 1400.0)
	var bumps := 5.0 * sin(p.x * 0.037 + p.y * 0.013) + 4.0 * sin(p.y * 0.041 - p.x * 0.015)
	return 330.0 * pow(f, 1.15) + 60.0 * (0.5 + 0.5 * sin(p.x * 0.011)) * minf(1.0, f * 4.0) + bumps * clampf((1420.0 - p.y) / 250.0, 0.0, 1.0)

func rock_at(p: Vector2) -> float:
	return 1.0 if posmod(floori(p.x / 320.0), 3) == 1 else 0.0

func has_trees(t: Vector2i) -> bool:
	return t.y < 178 and hash(t) % 100 < 85

func boulders(t: Vector2i) -> bool:
	var odds := 14 if posmod(floori(t.x / 40.0), 3) == 1 else 2
	return hash(t * 7 + Vector2i(3, 5)) % 100 < odds
