extends Node

signal changed

const MatchRules = preload("res://mods/tinos_pvp/lobby/match_rules.gd")
const Catalog = preload("res://mods/tinos_pvp/loadouts/catalog.gd")
const LoadoutLibrary = preload("res://mods/tinos_pvp/loadouts/library.gd")
const LOBBY_KEY := "tinos_pvp"
const PROTOCOL := "5"
const RULES_KEY := "tinos_pvp_rules"
const READY_KEY := "tinos_pvp_ready"
const MEMBER_KEY := "tinos_pvp_member"
const MATCH_KEY := "tinos_pvp_match"
const RETURN_KEY := "tinos_pvp_return"
const READY_EPOCH_KEY := "tinos_pvp_ready_epoch"
const LOADOUT_KEY := "tinos_pvp_kit"
const CAPACITY := 8

var lobby_id := 0
var owner_id := 0
var members: Array[Dictionary] = []
var rules := MatchRules.DEFAULTS.duplicate()
var status := ""
var creating := false
var locked := false
var waiting_for_round := false
var loadouts := LoadoutLibrary.new()
var _draft := MatchRules.DEFAULTS.duplicate()
var _waiting_for_steam := false
var _refresh_in := 0.0
var _steam_connected := false
var _missing_from_lobby := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	loadouts.load_saved()
	if ClassDB.class_exists(&"Steam"):
		Steam.lobby_created.connect(_on_created)


func _exit_tree() -> void:
	if lobby_id != 0 and Net != null and Net.steam_available():
		Steam.leaveLobby(lobby_id)


func _process(delta: float) -> void:
	_refresh_in -= delta
	if _refresh_in > 0.0:
		return
	_refresh_in = 0.5
	var connected := Net.steam_available()
	if lobby_id != 0 and not locked:
		_refresh()
	if connected != _steam_connected:
		_steam_connected = connected
		changed.emit()


func can_create() -> bool:
	return lobby_id == 0 and not _waiting_for_steam and Net.steam_available() and Net.mode == Net.Mode.OFFLINE \
		and not Net.get("_steam_hosting") and Net.get("_pending_steam_join_lobby") == 0


func can_edit() -> bool:
	return not locked and not creating and (lobby_id == 0 or is_host())


func can_open_campaign() -> bool:
	return not locked and not _waiting_for_steam


func can_start_match() -> bool:
	return not locked and not waiting_for_round and Net.mode == Net.Mode.OFFLINE and is_host()


func lock_match() -> void:
	locked = true
	waiting_for_round = false
	changed.emit()


func reopen(message: String, wait: bool = false) -> void:
	locked = false
	waiting_for_round = wait
	status = message
	_clear_ready()
	_refresh()
	changed.emit()


func launch_roster() -> Array[Dictionary]:
	if not can_start_match():
		return []
	_refresh()
	if not can_start_match() or int(Steam.getLobbyOwner(lobby_id)) != int(Steam.getSteamID()):
		return []
	return members.duplicate(true)


func is_host() -> bool:
	return lobby_id != 0 and Net.steam_available() and owner_id == Steam.getSteamID()


func create() -> void:
	if not can_create():
		return
	creating = true
	_waiting_for_steam = true
	status = "Opening a friends-only Steam lobby..."
	changed.emit()
	Steam.createLobby(Steam.LOBBY_TYPE_FRIENDS_ONLY, CAPACITY)


func accept_join(id: int) -> bool:
	if id == lobby_id or (_waiting_for_steam and Steam.getLobbyOwner(id) == Steam.getSteamID()):
		return true
	var protocol := String(Steam.getLobbyData(id, LOBBY_KEY))
	if protocol.is_empty():
		return false
	if protocol != PROTOCOL:
		Steam.leaveLobby(id)
		status = "This lobby uses a different version of Tino's PVP."
		changed.emit()
		return true
	leave()
	lobby_id = id
	status = "Joined the Steam lobby."
	Steam.setLobbyMemberData(lobby_id, MEMBER_KEY, PROTOCOL)
	_publish_loadout()
	_refresh()
	changed.emit()
	return true


func leave(leave_steam: bool = true) -> void:
	if leave_steam and lobby_id != 0 and Net.steam_available():
		Steam.leaveLobby(lobby_id)
	lobby_id = 0
	owner_id = 0
	_missing_from_lobby = 0
	members.clear()
	creating = false
	locked = false
	waiting_for_round = false
	status = ""
	rules = _draft.duplicate()
	changed.emit()


func invite() -> void:
	if locked or lobby_id == 0 or not Net.steam_available():
		return
	if Steam.has_method(&"isOverlayEnabled") and not Steam.isOverlayEnabled():
		status = "Enable the Steam Overlay to send invitations."
		changed.emit()
		return
	Steam.activateGameOverlayInviteDialog(lobby_id)


func toggle_ready() -> void:
	if locked or waiting_for_round or lobby_id == 0 or not Net.steam_available():
		return
	var local_id: int = Steam.getSteamID()
	if Catalog.decode(Steam.getLobbyMemberData(lobby_id, local_id, LOADOUT_KEY)).is_empty():
		return
	var ready_key := _ready_value()
	var ready := String(Steam.getLobbyMemberData(lobby_id, local_id, READY_KEY)) == ready_key
	Steam.setLobbyMemberData(lobby_id, READY_KEY, "0" if ready else ready_key)
	_refresh()


func loadout_changed(previous: Dictionary) -> void:
	if previous != loadouts.kit_at(loadouts.selected):
		_publish_loadout()
		if lobby_id != 0:
			_refresh()
	changed.emit()


func _publish_loadout() -> void:
	if lobby_id == 0 or locked or not Net.steam_available():
		return
	_clear_ready()
	Steam.setLobbyMemberData(lobby_id, LOADOUT_KEY, JSON.stringify(loadouts.kit_at(loadouts.selected)))


func _clear_ready() -> void:
	if lobby_id != 0 and Net.steam_available():
		Steam.setLobbyMemberData(lobby_id, READY_KEY, "0")


func _ready_value() -> String:
	return "ready:" + String(Steam.getLobbyData(lobby_id, READY_EPOCH_KEY))


func set_rule(key: String, value: int) -> void:
	if not can_edit() or not MatchRules.RANGES.has(key) or rules[key] == value:
		return
	var next := rules.duplicate()
	next[key] = value
	next = MatchRules.decode(JSON.stringify(next))
	if next.is_empty():
		return
	if lobby_id != 0 and not Steam.setLobbyData(lobby_id, RULES_KEY, JSON.stringify(next)):
		status = "Steam could not save the match settings. Try again."
		changed.emit()
		return
	_draft = next.duplicate()
	rules = next
	changed.emit()


func _on_created(result: int, id: int) -> void:
	if not _waiting_for_steam:
		return
	_waiting_for_steam = false
	var cancelled := not creating
	creating = false
	if cancelled or result != Steam.RESULT_OK:
		if result == Steam.RESULT_OK:
			Steam.leaveLobby(id)
		if not cancelled:
			status = "Steam could not create the lobby (result %d)." % result
		changed.emit()
		return
	if not Steam.setLobbyData(id, RULES_KEY, JSON.stringify(rules)) \
			or not Steam.setLobbyData(id, LOBBY_KEY, PROTOCOL):
		Steam.leaveLobby(id)
		status = "Steam could not publish the lobby. Try creating it again."
		changed.emit()
		return
	lobby_id = id
	Steam.setLobbyMemberData(lobby_id, MEMBER_KEY, PROTOCOL)
	_publish_loadout()
	status = "Lobby open. Invite your friends through Steam."
	_refresh()
	changed.emit()


func _refresh() -> void:
	if not Net.steam_available():
		leave()
		status = "Steam disconnected."
		changed.emit()
		return
	var local_id: int = Steam.getSteamID()
	var host: int = Steam.getLobbyOwner(lobby_id)
	var players: Array[Dictionary] = []
	var ready_value := _ready_value()
	var still_inside := false
	for index in range(clampi(Steam.getNumLobbyMembers(lobby_id), 0, CAPACITY)):
		var id: int = Steam.getLobbyMemberByIndex(lobby_id, index)
		if id == 0:
			continue
		still_inside = still_inside or id == local_id
		var display := String(Steam.getFriendPersonaName(id)).strip_edges().left(40)
		var kit := Catalog.decode(Steam.getLobbyMemberData(lobby_id, id, LOADOUT_KEY))
		players.append({
			"id": id,
			"name": display if not display.is_empty() else "Steam player",
			"local": id == local_id,
			"ready": not waiting_for_round and not kit.is_empty() and String(Steam.getLobbyMemberData(lobby_id, id, READY_KEY)) == ready_value,
			"kit": kit,
		})
	_missing_from_lobby = 0 if still_inside else _missing_from_lobby + 1
	if _missing_from_lobby >= 4:
		leave()
		status = "The Steam lobby is no longer available."
		changed.emit()
		return
	var synced := MatchRules.decode(Steam.getLobbyData(lobby_id, RULES_KEY))
	if synced.is_empty():
		synced = rules
	if owner_id != host or members != players or rules != synced:
		owner_id = host
		members = players
		rules = synced
		changed.emit()
