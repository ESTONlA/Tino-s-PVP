extends Node

const Catalog = preload("res://mods/tinos_pvp/loadouts/catalog.gd")
const ACTIVE_KEY := &"tinos_pvp_arena"
const STOCK_CITY := "res://scenes/world/brookhatten_world.tscn"
const TRAFFIC_DIRECTOR := "res://scripts/vehicles/mavs_traffic_director.gd"

var _campaign_saving := true
var _campaign_autosave_target := ""
var rules: Dictionary = {}
var loading_match := false
var _match_kits: Dictionary = {}
var _host_id := ""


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


func begin_match(match_rules: Dictionary, kits: Dictionary, host_id: String) -> bool:
	if not kits.has(host_id) or not _enter():
		return false
	rules = match_rules.duplicate(true)
	_match_kits = kits.duplicate(true)
	_host_id = host_id
	loading_match = true
	return true


func allows_peer(account: String) -> bool:
	return _match_kits.is_empty() or (account.begins_with("steam:") and _match_kits.has(account.trim_prefix("steam:")))


func has_match_kits() -> bool:
	return not _match_kits.is_empty()


func equip_player(player: Player) -> bool:
	if not has_match_kits() or not NetUtil.is_server(player):
		return false
	var id := _host_id
	if player.peer_id != NetUtil.SERVER_ID:
		id = String(Net._steam_account_of(player.peer_id)).trim_prefix("steam:")
	var kit: Dictionary = _match_kits.get(id, {})
	if kit.is_empty():
		return false
	var slots: Array[Dictionary] = [{}, {}]
	for index in 2:
		var id_key := StringName(kit[Catalog.SLOTS[index]])
		var item := ItemDB.get_item(id_key)
		if item == null:
			continue
		slots[index] = {"id": item.id, "count": 1}
		if item.uses_magazine():
			player.set_magazine_rounds(item.id, item.magazine_size)
	if not String(kit.throwable).is_empty():
		var throwable := StringName(kit.throwable)
		var stack_limit := maxi(1, ItemDB.max_stack(throwable))
		for offset in range(0, Catalog.GRENADE_COUNT, stack_limit):
			slots.append({"id": throwable, "count": mini(stack_limit, Catalog.GRENADE_COUNT - offset)})
	player.inventory.from_save_array(slots)
	player.inventory.set_selected(0)
	return true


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
	_match_kits.clear()
	_host_id = ""
	if SaveGame != null:
		SaveGame.enabled = _campaign_saving
		SaveGame.autosave_target = _campaign_autosave_target
