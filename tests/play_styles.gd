extends SceneTree
## godot --headless --path . -s tests/play_styles.gd
## Runs the same growing resort in different ways for some winters, and prints how each one does.
## Use it when tuning: careful play should do well, careless play should get into trouble.

func _init() -> void:
	for style: String in PlayStyles.ALL:
		for seed_value: int in [1, 2, 3]:
			print("%-9s %d | %s" % [style, seed_value, " | ".join(PlayStyles.play(style, seed_value, 8).map(PlayStyles.line))])
	quit()
