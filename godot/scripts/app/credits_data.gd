class_name CreditsData
extends Resource
## The asset ledger in a form the game can show. Made by tools/make_credits.gd
## from ASSETS.md, which is not part of a build.

const PATH := "res://resources/credits.tres"

## SHA-256 of the ledger this was made from, so that a test notices an old one.
@export var ledger_sha256 := ""
## One per row: kind, path, name, author, licence, source.
@export var entries: Array[Dictionary] = []
