class_name Readability
extends RefCounted
## Turns pairs of pictures into numbers about what can be told apart.
## The idea: take the scene with and without one thing. The pixels that change
## are that thing, and the picture without it is exactly what it stands in front of.

## A pixel belongs to the thing if any channel moves by this much (of 255).
const MOVED := 10
## Its background is what was behind it, and this far around it, in pixels.
const MARGIN := 4

## Machado, Oliveira and Fernandes 2009, severity 1.0, for linear RGB.
const PROTANOPIA: Array[Vector3] = [
	Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)]
const DEUTERANOPIA: Array[Vector3] = [
	Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)]

static var _to_linear := PackedFloat32Array()


## What one thing looks like inside `window`: its own colour and brightness,
## and those of what is around and behind it. Linear RGB.
class Patch:
	var pixels := 0
	var color := Vector3.ZERO
	var background := Vector3.ZERO
	## Brightness of the thing's lighter part (its upper quartile).
	var light := 0.0
	var dark := 0.0

	func contrast() -> float:
		return Readability.contrast(Readability.luminance(color), Readability.luminance(background))

	## By the part of the thing that differs most from what is behind it:
	## a person is seen by the lit side, or as a dark shape.
	func best_contrast() -> float:
		var behind := Readability.luminance(background)
		return maxf(Readability.contrast(light, behind), Readability.contrast(dark, behind))


static func linear(byte: int) -> float:
	if _to_linear.is_empty():
		for i in 256:
			_to_linear.append(Color8(i, 0, 0).srgb_to_linear().r)
	return _to_linear[byte]


static func luminance(color: Vector3) -> float:
	return color.dot(Vector3(0.2126, 0.7152, 0.0722))


## WCAG 2 contrast ratio, 1 to 21.
static func contrast(a: float, b: float) -> float:
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)


static func patch(with_it: Image, without_it: Image, window: Rect2i) -> Patch:
	var found := Patch.new()
	var size := with_it.get_size()
	window = window.grow(MARGIN).intersection(Rect2i(Vector2i.ZERO, size))
	var a := with_it.get_data()
	var b := without_it.get_data()
	var lights := PackedFloat32Array()
	var near := PackedByteArray()
	near.resize(window.get_area())
	for y in range(window.position.y, window.end.y):
		for x in range(window.position.x, window.end.x):
			var i := (y * size.x + x) * 3
			var moved := maxi(maxi(absi(a[i] - b[i]), absi(a[i + 1] - b[i + 1])), absi(a[i + 2] - b[i + 2]))
			if moved >= MOVED:
				var color := Vector3(linear(a[i]), linear(a[i + 1]), linear(a[i + 2]))
				found.color += color
				found.pixels += 1
				lights.append(luminance(color))
				_mark(near, window, x, y)
	var around := 0
	for y in window.size.y:
		for x in window.size.x:
			if near[y * window.size.x + x] == 0:
				continue
			var i := ((window.position.y + y) * size.x + window.position.x + x) * 3
			found.background += Vector3(linear(b[i]), linear(b[i + 1]), linear(b[i + 2]))
			around += 1
	found.background /= maxi(around, 1)
	found.color /= maxi(found.pixels, 1)
	if found.pixels > 0:
		lights.sort()
		@warning_ignore("integer_division")
		found.light = lights[lights.size() * 3 / 4]
		@warning_ignore("integer_division")
		found.dark = lights[lights.size() / 4]
	return found


## A plus shape around one pixel: cheap, and close enough to a disc.
static func _mark(near: PackedByteArray, window: Rect2i, x: int, y: int) -> void:
	var at := Vector2i(x, y) - window.position
	for step in range(-MARGIN, MARGIN + 1):
		if at.x + step >= 0 and at.x + step < window.size.x:
			near[at.y * window.size.x + at.x + step] = 1
		if at.y + step >= 0 and at.y + step < window.size.y:
			near[(at.y + step) * window.size.x + at.x] = 1


static func seen_with(color: Vector3, eyes: Array[Vector3]) -> Vector3:
	if eyes.is_empty():
		return color
	return Vector3(eyes[0].dot(color), eyes[1].dot(color), eyes[2].dot(color)).clampf(0.0, 1.0)


## CIE Lab, D65.
static func lab(color: Vector3) -> Vector3:
	var x := _lab_curve(color.dot(Vector3(0.4124564, 0.3575761, 0.1804375)) / 0.95047)
	var y := _lab_curve(color.dot(Vector3(0.2126729, 0.7151522, 0.0721750)))
	var z := _lab_curve(color.dot(Vector3(0.0193339, 0.1191920, 0.9503041)) / 1.08883)
	return Vector3(116.0 * y - 16.0, 500.0 * (x - y), 200.0 * (y - z))


static func _lab_curve(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0


## CIE76.
static func delta_e(a: Vector3, b: Vector3) -> float:
	return lab(a).distance_to(lab(b))


## Mean colour difference per pixel where either picture differs at all. Both are shrunk first.
static func mean_delta_e(a: Image, b: Image) -> float:
	var left := a.get_data()
	var right := b.get_data()
	var total := 0.0
	var count := 0
	for i in range(0, left.size(), 3):
		if left[i] == right[i] and left[i + 1] == right[i + 1] and left[i + 2] == right[i + 2]:
			continue
		total += delta_e(Vector3(linear(left[i]), linear(left[i + 1]), linear(left[i + 2])),
				Vector3(linear(right[i]), linear(right[i + 1]), linear(right[i + 2])))
		count += 1
	return total / maxi(count, 1)
