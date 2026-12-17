extends RefCounted

const Catalog = preload("res://mods/tinos_pvp/loadouts/catalog.gd")
const PATH := "user://tinos_pvp_loadouts.json"
const LIMIT := 10
const SCHEMA := 1

var loadouts: Array[Dictionary] = []
var selected := 0
var message := ""


func load_saved() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null or file.get_length() > 32768:
		message = "Could not read your saved loadouts."
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or data.get("schema") != SCHEMA or not data.get("loadouts") is Array:
		message = "Could not read your saved loadouts."
		return
	var active: Variant = data.get("selected")
	for index in mini(data.loadouts.size(), LIMIT):
		var kit := Catalog.validate(data.loadouts[index])
		if kit.is_empty():
			message = "Some saved loadouts contain equipment that is unavailable."
			continue
		loadouts.append(kit)
		if active == index + 1:
			selected = loadouts.size()


func kit_at(index: int) -> Dictionary:
	return Catalog.DEFAULT.duplicate() if index <= 0 else loadouts[index - 1].duplicate()


func save_kit(index: int, draft: Dictionary) -> bool:
	var kit := Catalog.validate(draft)
	if kit.is_empty():
		message = "Enter a name and choose a primary and secondary."
		return false
	var next := loadouts.duplicate()
	if index == -1 and next.size() < LIMIT:
		next.append(kit)
	elif index > 0 and index <= next.size():
		next[index - 1] = kit
	else:
		message = "You can save up to %d custom loadouts." % LIMIT
		return false
	return _save(next, next.size() if index == -1 else index)


func select(index: int) -> bool:
	return index >= 0 and index <= loadouts.size() and _save(loadouts, index)


func remove(index: int) -> bool:
	if index < 1 or index > loadouts.size():
		return false
	var next := loadouts.duplicate()
	next.remove_at(index - 1)
	var active := selected
	if selected == index:
		active = 0
	elif selected > index:
		active -= 1
	return _save(next, active)


func _save(next: Array[Dictionary], active: int) -> bool:
	var temporary := PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify({
		"schema": SCHEMA, "selected": active, "loadouts": next,
	}, "\t") + "\n"):
		message = "Could not save your loadouts."
		return false
	file.close()
	if DirAccess.rename_absolute(temporary, PATH) != OK:
		message = "Could not save your loadouts."
		return false
	loadouts = next
	selected = active
	message = ""
	return true
