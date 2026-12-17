extends Node

const SteamLobby = preload("res://mods/tinos_pvp/lobby/steam_lobby.gd")
const ArenaSession = preload("res://mods/tinos_pvp/arena/arena_session.gd")
const MatchRules = preload("res://mods/tinos_pvp/lobby/match_rules.gd")
const RoundController = preload("res://mods/tinos_pvp/arena/round_controller.gd")
const Catalog = preload("res://mods/tinos_pvp/loadouts/catalog.gd")
const LoadingScene = preload("res://mods/tinos_pvp/ui/arena_loading.tscn")

const STATE_KEY := "tinos_pvp_load_state"
const GO_KEY := "tinos_pvp_go"
const TIMEOUT_MSEC := 75000
const STATES := {"joining": "Connecting", "loading": "Loading", "ready": "Loaded", "failed": "Connection failed"}

var lobby: SteamLobby
var arena: ArenaSession
var rounds: RoundController
var _id := 0
var _token := ""
var _host := false
var _roster: Array[Dictionary] = []
var _local_state := ""
var _deadline := 0
var _poll_delay := 0.0
var _complete := false
var _overlay: CanvasLayer
var _list: ItemList
var _summary: Label
var _shown_rows: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.session_started.connect(_on_session_started)
	Net.session_ended.connect(_on_session_ended)
	Net.connection_failed.connect(_on_connection_failed)
	UIManager.local_player_changed.connect(_on_local_player_changed)


func start() -> void:
	var roster := lobby.launch_roster()
	if roster.is_empty() or _id != 0:
		return
	var id := lobby.lobby_id
	var players: Array[Dictionary] = []
	for player: Dictionary in roster:
		if Steam.getLobbyMemberData(id, player.id, SteamLobby.MEMBER_KEY) != SteamLobby.PROTOCOL:
			_report("%s needs the same Tino's PVP build before the match can start." % player.name)
			return
		if player.kit.is_empty():
			_report("Waiting for %s's loadout. If it does not appear, ask them to rejoin." % player.name)
			return
		players.append({"id": str(player.id), "name": player.name, "kit": player.kit})
	var owner := str(Steam.getSteamID())
	for index in players.size():
		if players[index].id == owner:
			var host_player: Dictionary = players.pop_at(index)
			players.push_front(host_player)
			break
	var payload := {
		"token": "%d-%d" % [Time.get_ticks_msec(), randi()],
		"owner": owner,
		"players": players,
		"rules": lobby.rules.duplicate(true),
	}
	if not _begin(id, payload, true):
		return
	await get_tree().process_frame
	if _id != id:
		return
	if not Net.tinos_pvp_host_steam(id, GameConfig.player_name):
		if _id != 0:
			_abort("Steam could not start hosting Arena.")
		return
	if _id == 0:
		return
	if not Steam.setLobbyJoinable(id, false) or not Steam.setLobbyData(id, SteamLobby.MATCH_KEY, JSON.stringify(payload)):
		_abort("Steam could not announce the Arena match to the lobby.")


func _process(delta: float) -> void:
	_poll_delay -= delta
	if _poll_delay > 0.0:
		return
	_poll_delay = 0.25
	if _id == 0:
		_check_for_launch()
	elif not _complete:
		_poll_launch()


func _check_for_launch() -> void:
	var id := lobby.lobby_id
	if id == 0 or lobby.locked or Net.mode != Net.Mode.OFFLINE or not Net.steam_available():
		return
	var raw := String(Steam.getLobbyData(id, SteamLobby.MATCH_KEY))
	if raw.is_empty():
		return
	var payload := decode_launch(raw, str(Steam.getLobbyOwner(id)), str(Steam.getSteamID()))
	if payload.is_empty():
		lobby.leave()
		_report("This Arena launch did not include this player or used incompatible settings.")
		return
	if not _begin(id, payload, false):
		return
	_join.call_deferred(id)


func _join(id: int) -> void:
	await get_tree().process_frame
	if _id == id and not Net.tinos_pvp_join_steam(id, GameConfig.player_name) and _id != 0:
		_abort("Steam could not connect to the Arena host.")


func _begin(id: int, payload: Dictionary, host: bool) -> bool:
	var kits: Dictionary = {}
	for player: Dictionary in payload.players:
		kits[player.id] = player.kit
	if not arena.begin_match(payload.rules, kits, payload.owner):
		return false
	_id = id
	_token = payload.token
	_host = host
	_roster.assign(payload.players)
	_deadline = Time.get_ticks_msec() + TIMEOUT_MSEC
	_complete = false
	rounds.arm(_token, str(Steam.getSteamID()))
	lobby.lock_match()
	_set_state("joining")
	_open_overlay()
	return true


func _poll_launch() -> void:
	if not Net.steam_available():
		_abort("Steam disconnected while Arena was loading.")
		return
	var present: Dictionary = {}
	for index in range(clampi(Steam.getNumLobbyMembers(_id), 0, SteamLobby.CAPACITY)):
		present[str(Steam.getLobbyMemberByIndex(_id, index))] = true
	var me := str(Steam.getSteamID())
	if not present.has(me) or str(Steam.getLobbyOwner(_id)) != String(_roster[0].id):
		_abort("The Arena lobby or its host is no longer available.")
		return
	var timed_out := Time.get_ticks_msec() >= _deadline
	var waiting := 0
	var loaded: Array[String] = []
	var rows: Array[String] = []
	for player: Dictionary in _roster:
		var state := _player_state(player.id, me, present)
		var label := String(STATES.get(state, "Waiting"))
		if state == "ready":
			loaded.append(player.id)
		elif state != "failed":
			waiting += 1
			if timed_out:
				label = "Timed out"
		rows.append("%s   |   %s" % [player.name, label])
	_render(rows, loaded.size())
	if _host:
		if not loaded.has(me):
			if timed_out:
				_abort("Brookhatten did not finish loading on the host.")
			return
		if waiting == 0 or timed_out:
			if not Steam.setLobbyData(_id, GO_KEY, _token + ":" + ",".join(loaded)):
				_abort("Steam could not finish the Arena launch.")
				return
			_finish(PackedStringArray(loaded))
		return
	var release := String(Steam.getLobbyData(_id, GO_KEY))
	if release.begins_with(_token + ":"):
		var allowed := release.trim_prefix(_token + ":").split(",", false)
		if not allowed.has(me) or _local_state != "ready":
			_abort("You did not finish loading before the host started Arena.")
			return
		_finish(allowed)
	elif Time.get_ticks_msec() >= _deadline + 10000:
		_abort("The host did not finish starting Arena in time.")


func _player_state(id: String, me: String, present: Dictionary) -> String:
	if not present.has(id):
		return "failed"
	if id == me:
		return _local_state
	var raw := String(Steam.getLobbyMemberData(_id, int(id), STATE_KEY))
	return raw.trim_prefix(_token + ":") if raw.begins_with(_token + ":") else ""


func _set_state(state: String) -> void:
	_local_state = state
	if Net.steam_available():
		Steam.setLobbyMemberData(_id, STATE_KEY, _token + ":" + state)


func _on_session_started() -> void:
	if _id != 0:
		UIManager.set_cinematic(true)
		if _local_state != "ready":
			_set_state("loading")


func _on_local_player_changed(player: Node) -> void:
	if _id != 0 and not _complete and player != null:
		_set_state("ready")


func _on_connection_failed(reason: String) -> void:
	if _id != 0 and Net.mode == Net.Mode.OFFLINE:
		_abort(reason if not reason.is_empty() else "The Arena connection was cancelled.")


func _on_session_ended(reason: String) -> void:
	if _id != 0:
		var was_loading := not _complete
		_reset()
		if was_loading:
			_report(reason)


func _finish(loaded: PackedStringArray) -> void:
	_complete = true
	if _host:
		var participants: Array[Dictionary] = _roster.filter(func(player: Dictionary) -> bool: return player.id in loaded)
		rounds.start(arena.rules, participants)
	arena.loading_match = false
	_close_overlay()
	if loaded.size() < _roster.size():
		UIManager.toast("Arena started with %d of %d players. Some players could not connect or load in time." % [loaded.size(), _roster.size()], 2, 8.0)


func _abort(reason: String) -> void:
	_set_state("failed")
	var id := _id
	var native_lobby := Net.steam_lobby_id == id
	_reset()
	if Net.is_online() or native_lobby:
		Net.leave(reason)
	elif Net.steam_available():
		Steam.leaveLobby(id)
	arena.finish()
	UIManager.set_cinematic(false)
	_report(reason)


func _reset() -> void:
	_id = 0
	_token = ""
	_complete = false
	_roster.clear()
	_shown_rows.clear()
	rounds.reset()
	lobby.leave(false)
	_close_overlay()


func _report(reason: String) -> void:
	lobby.status = reason
	lobby.changed.emit()
	UIManager.toast(reason, 2, 8.0)


func _open_overlay() -> void:
	_overlay = LoadingScene.instantiate() as CanvasLayer
	var center := _overlay.get_node(^"Center") as Control
	center.theme = UITheme.get_theme()
	UITheme.apply_tree(center)
	_list = _overlay.get_node(^"%Players") as ItemList
	_summary = _overlay.get_node(^"%Summary") as Label
	var cancel := _overlay.get_node(^"%CancelButton") as Button
	cancel.pressed.connect(func() -> void: _abort("Arena launch cancelled."))
	add_child(_overlay)
	var rows: Array[String] = []
	for player: Dictionary in _roster:
		rows.append("%s   |   Connecting" % player.name)
	_render(rows, 0)


func _close_overlay() -> void:
	if is_instance_valid(_overlay):
		_overlay.hide()
		_overlay.queue_free()
		_overlay = null


func _render(rows: Array[String], loaded: int) -> void:
	_summary.text = "%d / %d players loaded" % [loaded, _roster.size()]
	if rows == _shown_rows:
		return
	_list.clear()
	for row: String in rows:
		_list.add_item(row)
	_shown_rows = rows


static func decode_launch(raw: String, owner: String, local_id: String) -> Dictionary:
	if raw.is_empty() or raw.length() > 3500 or owner == "0":
		return {}
	var data: Variant = JSON.parse_string(raw)
	if not data is Dictionary or data.get("owner") != owner or not data.get("token") is String:
		return {}
	var token: String = data.token
	var players: Variant = data.get("players")
	if token.is_empty() or token.length() > 40 or ":" in token or not players is Array \
			or players.is_empty() or players.size() > SteamLobby.CAPACITY:
		return {}
	var ids: Array[String] = []
	var roster: Array[Dictionary] = []
	for player: Variant in players:
		if not player is Dictionary or not player.get("id") is String or not player.get("name") is String:
			return {}
		var id: String = player.id
		if not id.is_valid_int() or int(id) <= 0 or id in ids or player.name.length() > 40:
			return {}
		var kit := Catalog.validate(player.get("kit"))
		if kit.is_empty():
			return {}
		ids.append(id)
		roster.append({"id": id, "name": player.name, "kit": kit})
	var rules := MatchRules.decode(JSON.stringify(data.get("rules")))
	if ids[0] != owner or not ids.has(local_id) or rules.is_empty():
		return {}
	return {"token": token, "owner": owner, "players": roster, "rules": rules}
