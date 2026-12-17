extends RefCounted

const SLOTS := ["primary", "secondary", "throwable"]
const ITEMS := {
	"primary": ["rifle", "shotgun"],
	"secondary": ["pistol", "knife", "police_baton"],
	"throwable": ["grenade"],
}
const NAME_LIMIT := 24
const GRENADE_COUNT := 10
const DEFAULT := {"name": "Standard", "primary": "rifle", "secondary": "pistol", "throwable": "grenade"}


static func options(slot: String) -> Array[String]:
	var result: Array[String] = []
	for id: String in ITEMS[slot]:
		var item := ItemDB.get_item(StringName(id))
		if item == null or not item.resource_path.begins_with("res://resources/items/"):
			continue
		match slot:
			"primary":
				if item.is_gun() and item.long_gun:
					result.append(id)
			"secondary":
				if item.is_melee_weapon() or (item.is_gun() and not item.long_gun):
					result.append(id)
			"throwable":
				if item.is_throwable():
					result.append(id)
	return result


static func clean_name(raw: String) -> String:
	var name := ""
	for character: String in raw.left(NAME_LIMIT):
		var code := character.unicode_at(0)
		if code >= 32 and code != 127 and code != 0x2028 and code != 0x2029:
			name += character
	return name.strip_edges()


static func validate(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("name") is String:
		return {}
	var name := clean_name(raw.name)
	if name.is_empty():
		return {}
	var kit := {"name": name}
	for slot: String in SLOTS:
		var id: Variant = raw.get(slot)
		if not id is String or (not (slot == "throwable" and id.is_empty()) and id not in options(slot)):
			return {}
		kit[slot] = id
	return kit


static func decode(raw: String) -> Dictionary:
	return validate(JSON.parse_string(raw)) if raw.length() <= 512 else {}


static func item_label(id: String) -> String:
	if id.is_empty():
		return "None"
	var name := ItemDB.display_name(StringName(id))
	return "%s ×%d" % [name, GRENADE_COUNT] if id == "grenade" else name


static func summary(kit: Dictionary) -> String:
	if kit.is_empty():
		return "Waiting for loadout"
	var names: PackedStringArray = []
	for slot: String in SLOTS:
		if not String(kit[slot]).is_empty():
			names.append(item_label(kit[slot]))
	return " / ".join(names)
