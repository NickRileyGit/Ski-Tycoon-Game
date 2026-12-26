# Ski Tycoon

A retro-style game about buying a mountain and building a ski resort on it.
Made with [Godot 4.8](https://godotengine.org/download) (the standard version, not .NET).

## Run it on a Mac

1. Get the code: on the GitHub page, click the green **Code** button, then **Download ZIP**, and double-click the file to unzip it.
2. Open Godot. In the project list, click **Import**.
3. Pick the unzipped folder, choose `project.godot`, and click **Import** again.
4. Press the **Play** button at the top right (or Command+B).

## Moving around

| | Scroll | Zoom |
|---|---|---|
| Trackpad | two fingers | pinch |
| Mouse | drag | wheel |
| Touch | drag | pinch |
| Keyboard | arrows or WASD | + and - |

The land goes on forever to the left and right. It stops at the sky and the valley floor.

## Where things are

- `main.tscn` is the scene that runs.
- `mountain/terrain.gd` is the shape of the land.
- `mountain/land_cover.gd` decides where trees and boulders stand, and tracks cleared tiles.
- `mountain/slice_painter.gd` and `mountain/mountain_view.gd` draw it, one slice at a time, in the background.
- `mountain/map_camera.gd` is scrolling and zooming.

One tile is 8 by 8 art pixels, about 80 feet. Row 0 is at the summit and row 186 at the valley floor. Columns run left (negative) and right with no limit.

Check the mountain rules with:

    godot --headless --script res://mountain/tests/test_mountain.gd

The font is Pixelify Sans, under the SIL Open Font License (`fonts/PIXELIFY_SANS_LICENSE.txt`).
