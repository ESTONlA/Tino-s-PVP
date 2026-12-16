extends RefCounted

const DEFAULTS := {"map": "arena", "minutes": 10, "points": 25, "respawn": 5}
const RANGES := {"minutes": Vector2i(1, 60), "points": Vector2i(1, 100), "respawn": Vector2i(1, 30)}


static func decode(payload: String) -> Dictionary:
	if payload.length() > 256:
		return {}
	var parsed: Variant = JSON.parse_string(payload)
	if not parsed is Dictionary or parsed.get("map") != DEFAULTS.map:
		return {}
	var result := DEFAULTS.duplicate()
	for key: String in RANGES:
		var value: Variant = parsed.get(key)
		if not (value is float or value is int):
			return {}
		var bounds: Vector2i = RANGES[key]
		if value < bounds.x or value > bounds.y or value != floor(value):
			return {}
		result[key] = int(value)
	return result
