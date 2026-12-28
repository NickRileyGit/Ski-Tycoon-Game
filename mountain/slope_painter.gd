class_name SlopePainter
## Works out the slope difficulty view of one slice: how steep and how high the ground is
## at every pixel, with trail signs stamped on it. snow.gdshader turns that into colors and
## height lines. Trees are left out, so nothing covers the ground. Runs on a worker thread.
##
## Red is the slope (255 is 100%). Green and blue are the height, coarse and fine, up to
## SlicePainter.MARKED_HEIGHT. Alpha is 0 for sky, or 1 + shade + 8 * sign, where sign is 1
## for the inside of a trail sign and 2 for its edge.

const WIDTH := SlicePainter.WIDTH
const ROWS := SlicePainter.ROWS
const FIRST := SlicePainter.FIRST
const EDGE := SlicePainter.EDGE

const EXTREME := 0.6         ## Still a black run, but it needs the most snow of all.
const FLAT := 0.06           ## Skiers barely slide here, so it gets no sign.
const FT_PER_PX := Balance.SLOPE_SCALE * Balance.FT_PER_PX   ## Real feet of height for each pixel of it.
const LABEL_FT := 250.0      ## A height is written on every thick line.
const SIGN_ROWS := 32        ## Ground from one sign to the next one straight below it.

const CIRCLE := ["..ooo..", ".o###o.", "o#####o", "o#####o", "o#####o", ".o###o.", "..ooo.."]
const SQUARE := ["ooooooo", "o#####o", "o#####o", "o#####o", "o#####o", "o#####o", "ooooooo"]
const DIAMOND := ["...o...", "..o#o..", ".o###o.", "o#####o", ".o###o.", "..o#o..", "...o..."]
const DIAMONDS := ["...o.....o...", "..o#o...o#o..", ".o###o.o###o.", "o#####o#####o", ".o###o.o###o.", "..o#o...o#o..", "...o.....o..."]


class Lay:
	var image: Image
	var labels: Array[Vector3] = []   ## Picture x and y, and feet above the valley floor.


## Which of the four kinds of ground a slope is, 0 to 3.
static func kind(slope: float) -> int:
	return 3 if slope >= EXTREME else ["green", "blue", "black"].find(Land.rating(slope))


static func sign_for(kind_: int) -> Array:
	return [CIRCLE, SQUARE, DIAMOND, DIAMONDS][kind_]


static func survey(index: int, behind := false, above := false) -> Lay:
	var ground := PackedFloat32Array()
	if behind:
		ground = SlicePainter._turned_ground(index)
	else:
		for near in range(index - 2, index + 2):
			ground.append_array(Terrain.strip(near))
	var tones := SlicePainter._tones(ground, SlicePainter._blank_grid())
	var slopes := _slopes(ground)
	var tall := Terrain.BACK_HEIGHT if behind else Terrain.ABOVE_HEIGHT if above else SlicePainter.HEIGHT
	var horizon := Terrain.BACK_TOP if behind else Terrain.ABOVE_TOP if above else Terrain.PICTURE_TOP
	var tilt := Terrain.ABOVE_TILT if above else Terrain.TILT
	var rise := Terrain.ABOVE_RISE if above else 1.0
	var out := PackedInt32Array()
	out.resize(WIDTH * tall)
	var lay := Lay.new()
	var signs: Array[Vector3i] = []
	var height := PackedFloat32Array()
	var dark := PackedFloat32Array()
	var steep := PackedFloat32Array()
	for list: PackedFloat32Array in [height, dark, steep]:
		list.resize(ROWS)
	for lx in WIDTH:
		var a := (lx % 4) / 4.0
		var g := (FIRST + lx / 4) * ROWS
		var t := (EDGE + lx / 4) * ROWS
		for row in ROWS:
			height[row] = lerpf(ground[g + row], ground[g + ROWS + row], a)
			dark[row] = lerpf(tones[t + row], tones[t + ROWS + row], a)
			steep[row] = lerpf(slopes[t + row], slopes[t + ROWS + row], a)
		# Signs keep clear of the edges of the slice, so none is cut in half.
		var sign_row := SIGN_ROWS / 2 if lx % 64 == 16 else 0 if lx % 64 == 48 else -1
		var lowest := tall
		var nearest := SlicePainter._nearest_row(index * WIDTH + lx, behind)
		var nearer := height[nearest / 4 + 1]
		for away in range(nearest, -1, -1):
			var row := away >> 2
			var b := (away & 3) * 0.25
			var h := height[row] + (height[row + 1] - height[row]) * b
			var top := roundi(horizon + away * tilt - h * rise)
			if top < lowest:
				top = maxi(top, 0)
				if behind and lowest == tall:
					# Below the first ground is the cloud, which stays out of this view.
					lowest = top
					nearer = h
					continue
				var slope := steep[row] + (steep[row + 1] - steep[row]) * b
				var dither: float = SlicePainter.DITHER[(away & 3) * 4 + (lx & 3)] / 16.0 - 0.5
				var shade := clampi(roundi(dark[row] + (dark[row + 1] - dark[row]) * b + dither * 0.8), 0, 4)
				var fine := clampi(int(h / SlicePainter.MARKED_HEIGHT * 65535.0), 0, 65535)
				var value := mini(255, int(slope * 255.0)) | (fine >> 8) << 8 | (fine & 255) << 16 | (1 + shade) << 24
				for line in range(top, lowest):
					out[line * WIDTH + lx] = value
				lowest = top
				if sign_row >= 0 and away % SIGN_ROWS == sign_row and slope >= FLAT:
					signs.append(Vector3i(lx, top, kind(slope)))
				if lx == WIDTH / 2:
					var level := maxi(floori(h * FT_PER_PX / LABEL_FT), floori(nearer * FT_PER_PX / LABEL_FT))
					if level > 0 and floori(minf(h, nearer) * FT_PER_PX / LABEL_FT) != level:
						lay.labels.append(Vector3(index * WIDTH + lx, top, level * LABEL_FT))
			nearer = h
	var bytes := out.to_byte_array()
	for s in signs:
		_stamp(bytes, tall, s)
	lay.image = Image.create_from_data(WIDTH, tall, false, Image.FORMAT_RGBA8, bytes)
	return lay


## The same slope the rest of the game goes by, at every spot. See Land.slope.
static func _slopes(ground: PackedFloat32Array) -> PackedFloat32Array:
	var out := SlicePainter._blank_grid()
	var at := 0
	for col in range(-EDGE, SlicePainter.COLS + EDGE + 1):
		var g := (FIRST + col) * ROWS
		for row in ROWS:
			var dx := ground[g + ROWS + row] - ground[g - ROWS + row]
			var dy := ground[g + mini(row + 1, ROWS - 1)] - ground[g + maxi(row - 1, 0)]
			out[at] = Balance.SLOPE_SCALE * sqrt(dx * dx + dy * dy) / 8.0
			at += 1
	return out


static func _stamp(bytes: PackedByteArray, tall: int, spot: Vector3i) -> void:
	var rows := sign_for(spot.z)
	var wide: int = rows[0].length()
	for j in rows.size():
		var y: int = spot.y + j - rows.size() / 2
		if y < 0 or y >= tall:
			continue
		for i in wide:
			var at := (y * WIDTH + spot.x + i - wide / 2) * 4 + 3
			if rows[j][i] != "." and bytes[at] > 0:
				bytes[at] = (bytes[at] & 7) + (8 if rows[j][i] == "#" else 16)
