extends Node

const ACTIVE_KEY := &"tinos_pvp_arena"
const STOCK_CITY := "res://scenes/world/brookhatten_world.tscn"
const TRAFFIC_DIRECTOR := "res://scripts/vehicles/mavs_traffic_director.gd"

var _campaign_saving := true
var _campaign_autosave_target := ""
var rules: Dictionary = {}
var loading_match := false
var _match_players: Array[String] = []


func _ready() -> void:
	Net.session_ended.connect(_on_session_ended)


func _exit_tree() -> void:
	finish()


func explore() -> bool:
	if not _enter():
		return false
	if not Net.play_solo(GameConfig.player_name):
		finish()
		return false
	return true


func begin_match(match_rules: Dictionary, players: Array[String]) -> bool:
	if not _enter():
		return false
	rules = match_rules.duplicate(true)
	_match_players = players.duplicate()
	loading_match = true
	return true


func allows_peer(account: String) -> bool:
	return _match_players.is_empty() or (account.begins_with("steam:") and account.trim_prefix("steam:") in _match_players)


func wait_for_launch() -> void:
	while loading_match and Net.is_online() and is_inside_tree():
		await get_tree().process_frame


func _enter() -> bool:
	if Net.mode != Net.Mode.OFFLINE or Engine.has_meta(ACTIVE_KEY):
		return false
	_campaign_saving = SaveGame.enabled
	_campaign_autosave_target = SaveGame.autosave_target
	SaveGame.enabled = false
	SaveGame.autosave_target = ""
	Engine.set_meta(ACTIVE_KEY, self)
	return true


func prepare_world(world: Node) -> void:
	if world is WorldRuntime:
		world.bake_npc_navmesh = false
		world.prewarm_streaming_assets = false
	_strip_population(world)


func _strip_population(parent: Node) -> void:
	for child: Node in parent.get_children():
		if child is Npc or (child is Vehicle and child.has_meta(&"ambient_traffic")):
			child.free()
			continue
		var script := child.get_script() as Script
		if child is NpcDirector or child is PoliceChaseDirector \
				or (script != null and script.resource_path == TRAFFIC_DIRECTOR):
			child.process_mode = Node.PROCESS_MODE_DISABLED
		_strip_population(child)


func _on_session_ended(_reason: String) -> void:
	finish()


func finish() -> void:
	if not Engine.has_meta(ACTIVE_KEY) or Engine.get_meta(ACTIVE_KEY) != self:
		return
	Engine.remove_meta(ACTIVE_KEY)
	loading_match = false
	rules.clear()
	_match_players.clear()
	if SaveGame != null:
		SaveGame.enabled = _campaign_saving
		SaveGame.autosave_target = _campaign_autosave_target
