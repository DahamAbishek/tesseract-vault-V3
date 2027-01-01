class_name BackgroundWriter
extends RefCounted
## Writes files on another thread, one at a time. Making a file took 15 to
## 30 ms on the test machine, which is a visible hitch in the middle of a beat.
## Everything here is called from the main thread. Only the job runs elsewhere.

const NONE := -1

var _task := NONE
var _running := Callable()
var _waiting := Callable()


## `job` runs soon. If another is still waiting, this one takes its place:
## a newer save makes an older one pointless.
func start(job: Callable) -> void:
	_waiting = job
	poll()


## Call it now and then: it starts the job that had to wait.
func poll() -> void:
	if _task != NONE and not WorkerThreadPool.is_task_completed(_task):
		return
	_finish()
	if _waiting.is_valid():
		_running = _waiting
		_waiting = Callable()
		_task = WorkerThreadPool.add_task(_running)


## Returns once nothing is left to do. Before reading or removing the files,
## and before the game closes.
func flush() -> void:
	while _task != NONE or _waiting.is_valid():
		_finish()
		poll()


func _finish() -> void:
	if _task != NONE:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = NONE
