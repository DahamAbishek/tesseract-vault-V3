class_name FrameMeter
extends RefCounted
## Turns frame times, in milliseconds, into the numbers the budget is about.
## Shared by the speed tests and the self-test of an exported build.


static func mean(times: PackedFloat64Array) -> float:
	var total := 0.0
	for ms in times:
		total += ms
	return total / times.size()


static func slowest(times: PackedFloat64Array) -> float:
	var sorted := times.duplicate()
	sorted.sort()
	return sorted[-1]


## Fewest frames inside any one-second window.
static func worst_second(times: PackedFloat64Array) -> int:
	var worst := times.size()
	var start := 0
	var window := 0.0
	for end in times.size():
		window += times[end]
		while window >= 1000.0:
			worst = mini(worst, end - start + 1)
			window -= times[start]
			start += 1
	return worst


## Milliseconds until the next frame, by the wall clock.
static func next_frame(tree: SceneTree) -> float:
	var began := Time.get_ticks_usec()
	await tree.process_frame
	return (Time.get_ticks_usec() - began) / 1000.0
