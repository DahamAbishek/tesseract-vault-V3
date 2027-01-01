class_name CharacterLook
extends RefCounted
## What one kind of person wears. Cloth is desaturated on purpose: saturated
## colour belongs to what the guards have noticed.

var model := ""
var jacket := Color.BLACK
var trousers := Color.BLACK
var boots := Color("#17181b")
var gloves := Color.TRANSPARENT
## Belt, vest, holster or backpack.
var gear := Color("#1e2024")
var has_cap := false


static func player() -> CharacterLook:
	var look := CharacterLook.new()
	look.model = "Female"
	look.jacket = Color("#3d3a40")
	look.trousers = Color("#8b8474")
	look.gear = Color("#6b5f4c")
	return look


## Guards come in two looks, in turn.
static func guard(number: int) -> CharacterLook:
	var look := CharacterLook.new()
	look.has_cap = true
	look.gloves = Color("#1d1e21")
	if number % 2 == 0:
		look.model = "Male"
		look.jacket = Color("#34425f")
		look.trousers = Color("#232a39")
	else:
		look.model = "Female"
		look.jacket = Color("#565c40")
		look.trousers = Color("#33372a")
	return look
