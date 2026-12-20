@tool
extends RefCounted
## Builds a tangent-space normal map from a pixel art sprite sheet, one frame at a time.
##
## Height = bevel from the alpha outline + a bit of brightness. The normal comes from a
## Sobel filter over that height. Transparent pixels get a flat normal.


const Settings := preload("normal_settings.gd")

## Pixels with alpha below this value (0-255) count as empty.
const ALPHA_THRESHOLD: int = 128
## Chamfer cost of a diagonal step in the distance transform.
const DIAGONAL_COST: float = 1.41421356
## Distance used for opaque pixels before the transform runs.
const FAR_DISTANCE: float = 1.0e9
## Encoded flat normal (0, 0, 1) as RGBA8.
const FLAT_NORMAL: PackedByteArray = [128, 128, 255, 255]


## Returns a new RGBA8 image with the normal map of [param source].
## Pixels outside the frame grid (when the size is not divisible) keep a flat normal.
static func generate(source: Image, settings: Settings) -> Image:
	var image: Image = source.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)

	var width: int = image.get_width()
	var height: int = image.get_height()
	var src: PackedByteArray = image.get_data()
	var out := PackedByteArray()
	out.resize(width * height * 4)
	for i: int in width * height:
		out[i * 4] = FLAT_NORMAL[0]
		out[i * 4 + 1] = FLAT_NORMAL[1]
		out[i * 4 + 2] = FLAT_NORMAL[2]
		out[i * 4 + 3] = FLAT_NORMAL[3]

	var hframes: int = maxi(1, settings.hframes)
	var vframes: int = maxi(1, settings.vframes)
	var frame_size := Vector2i(width / hframes, height / vframes)
	if frame_size.x > 0 and frame_size.y > 0:
		for fy: int in vframes:
			for fx: int in hframes:
				var origin := Vector2i(fx * frame_size.x, fy * frame_size.y)
				_process_frame(src, out, width, origin, frame_size, settings)

	return Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, out)


## Writes the normals of one frame into [param out].
## The frame is surrounded by a margin filled according to the edge mode, so the distance
## transform and the Sobel filter see the right neighbours at the frame borders.
static func _process_frame(src: PackedByteArray, out: PackedByteArray, image_width: int,
		origin: Vector2i, size: Vector2i, settings: Settings) -> void:
	var pad: int = _get_padding(settings)
	var padded := size + Vector2i(pad, pad) * 2
	var count: int = padded.x * padded.y
	var dist := PackedFloat32Array()
	dist.resize(count)
	var lum := PackedFloat32Array()
	lum.resize(count)

	for py: int in padded.y:
		for px: int in padded.x:
			var local := Vector2i(px - pad, py - pad)
			var inside: bool = local.x >= 0 and local.y >= 0 and local.x < size.x and local.y < size.y
			if not inside:
				if settings.edge_mode == Settings.EdgeMode.OUTLINE:
					continue
				local = _map_outside(local, size, settings.edge_mode)
			var i: int = py * padded.x + px
			var si: int = ((origin.y + local.y) * image_width + origin.x + local.x) * 4
			if src[si + 3] < ALPHA_THRESHOLD:
				continue
			dist[i] = FAR_DISTANCE
			var l: float = (0.299 * src[si] + 0.587 * src[si + 1] + 0.114 * src[si + 2]) / 255.0
			lum[i] = 1.0 - l if settings.invert_luminance else l

	_distance_transform(dist, padded)
	var heights: PackedFloat32Array = _build_heights(dist, lum, settings)
	_write_normals(heights, dist, out, image_width, origin, size, pad, settings)


## Margin around each frame. OUTLINE only needs one empty ring; CLAMP and WRAP need enough
## real pixels that the empty ring at the very edge stays farther away than the bevel.
static func _get_padding(settings: Settings) -> int:
	if settings.edge_mode == Settings.EdgeMode.OUTLINE:
		return 1
	return ceili(settings.bevel_width) + 2


## Frame-local coordinate used for a pixel outside the frame.
static func _map_outside(local: Vector2i, size: Vector2i, mode: Settings.EdgeMode) -> Vector2i:
	if mode == Settings.EdgeMode.WRAP:
		return Vector2i(posmod(local.x, size.x), posmod(local.y, size.y))
	return Vector2i(clampi(local.x, 0, size.x - 1), clampi(local.y, 0, size.y - 1))


## Two-pass chamfer distance from every opaque pixel to the nearest empty one.
## Anything outside the (padded) buffer counts as empty.
static func _distance_transform(dist: PackedFloat32Array, size: Vector2i) -> void:
	for y: int in size.y:
		for x: int in size.x:
			var i: int = y * size.x + x
			if dist[i] == 0.0:
				continue
			var d: float = dist[i]
			d = minf(d, _dist_at(dist, size, x - 1, y) + 1.0)
			d = minf(d, _dist_at(dist, size, x, y - 1) + 1.0)
			d = minf(d, _dist_at(dist, size, x - 1, y - 1) + DIAGONAL_COST)
			d = minf(d, _dist_at(dist, size, x + 1, y - 1) + DIAGONAL_COST)
			dist[i] = d

	for y: int in range(size.y - 1, -1, -1):
		for x: int in range(size.x - 1, -1, -1):
			var i: int = y * size.x + x
			if dist[i] == 0.0:
				continue
			var d: float = dist[i]
			d = minf(d, _dist_at(dist, size, x + 1, y) + 1.0)
			d = minf(d, _dist_at(dist, size, x, y + 1) + 1.0)
			d = minf(d, _dist_at(dist, size, x + 1, y + 1) + DIAGONAL_COST)
			d = minf(d, _dist_at(dist, size, x - 1, y + 1) + DIAGONAL_COST)
			dist[i] = d


## Height of every pixel of the frame: bevel ramp plus brightness detail. Empty pixels are 0.
static func _build_heights(dist: PackedFloat32Array, lum: PackedFloat32Array,
		settings: Settings) -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	heights.resize(dist.size())
	for i: int in dist.size():
		if dist[i] == 0.0:
			continue
		var t: float = 1.0
		if settings.bevel_width > 0.0:
			t = clampf(dist[i] / settings.bevel_width, 0.0, 1.0)
		if settings.profile == Settings.Profile.ROUND:
			t = sqrt(1.0 - (1.0 - t) * (1.0 - t))
		heights[i] = t + lum[i] * settings.luminance_mix
	return heights


## Sobel over the padded height field; only the frame itself (not the margin) is written.
static func _write_normals(heights: PackedFloat32Array, dist: PackedFloat32Array,
		out: PackedByteArray, image_width: int, origin: Vector2i, frame_size: Vector2i,
		pad: int, settings: Settings) -> void:
	var size := frame_size + Vector2i(pad, pad) * 2
	# Sobel sums 4 differences 2 px apart, so dividing by 8 gives roughly height per pixel.
	var scale: float = settings.strength / 8.0
	var y_sign: float = -1.0 if settings.invert_y else 1.0
	for y: int in range(pad, pad + frame_size.y):
		for x: int in range(pad, pad + frame_size.x):
			if dist[y * size.x + x] == 0.0:
				continue
			var tl: float = _height_at(heights, size, x - 1, y - 1)
			var tc: float = _height_at(heights, size, x, y - 1)
			var tr: float = _height_at(heights, size, x + 1, y - 1)
			var ml: float = _height_at(heights, size, x - 1, y)
			var mr: float = _height_at(heights, size, x + 1, y)
			var bl: float = _height_at(heights, size, x - 1, y + 1)
			var bc: float = _height_at(heights, size, x, y + 1)
			var br: float = _height_at(heights, size, x + 1, y + 1)
			var dx: float = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)
			var dy: float = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)

			# Image Y grows downwards; OpenGL normals want green pointing up.
			var normal := Vector3(-dx * scale, dy * scale * y_sign, 1.0).normalized()
			var oi: int = ((origin.y + y - pad) * image_width + origin.x + x - pad) * 4
			out[oi] = roundi((normal.x * 0.5 + 0.5) * 255.0)
			out[oi + 1] = roundi((normal.y * 0.5 + 0.5) * 255.0)
			out[oi + 2] = roundi((normal.z * 0.5 + 0.5) * 255.0)
			out[oi + 3] = 255


## Distance at (x, y), or 0 when outside the buffer.
static func _dist_at(dist: PackedFloat32Array, size: Vector2i, x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= size.x or y >= size.y:
		return 0.0
	return dist[y * size.x + x]


## Height at (x, y), or 0 when outside the buffer.
static func _height_at(heights: PackedFloat32Array, size: Vector2i, x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= size.x or y >= size.y:
		return 0.0
	return heights[y * size.x + x]
