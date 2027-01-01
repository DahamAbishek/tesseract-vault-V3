class_name AppInfo
extends RefCounted
## What the game is called and who made it.

## Shown in the credits. They have no author line while this is empty.
const AUTHOR := ""


static func title() -> String:
	return ProjectSettings.get_setting("application/config/name")


static func version() -> String:
	return ProjectSettings.get_setting("application/config/version")
