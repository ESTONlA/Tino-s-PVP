extends Node

signal lobby_requested

const SteamLobby = preload("res://mods/tinos_pvp/lobby/steam_lobby.gd")
const ArenaSession = preload("res://mods/tinos_pvp/arena/arena_session.gd")
const MatchRules = preload("res://mods/tinos_pvp/lobby/match_rules.gd")
const RoundController = preload("res://mods/tinos_pvp/arena/round_controller.gd")
const Catalog = preload("res://mods/tinos_pvp/loadouts/catalog.gd")
const LoadingScene = preload("res://mods/tinos_pvp/ui/arena_loading.tscn")

const STATE_KEY := "tinos_pvp_load_state"
const GO_KEY := "tinos_pvp_go"
const TIMEOUT_MSEC := 75000
const RESULTS_MSEC := 12000
const STATES := {"joining": "Connecting", "loading": "Loading", "ready": "Loaded", "failed": "Connection failed", "left": "Disconnected"}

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
var _peer_accounts: Dictionary = {}
var _departed: Dictionary = {}
var _ending := false
var _return_at := 0
var _ignored_token := ""
var _waiting_owner := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.session_started.connect(_on_session_started)
	Net.session_ended.connect(_on_session_ended)
	Net.connection_failed.connect(_on_connection_failed)
	Net.peer_ready.connect(_on_peer_ready)
	Net.peer_left.connect(_on_peer_left)
	UIManager.local_player_changed.connect(_on_local_player_changed)
	rounds.results_started.connect(_on_results_started)
	rounds.return_requested.connect(_return_group)
	rounds.leave_requested.connect(func() -> void: _leave_match("Left Arena."))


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
	if _id != id or _token != payload.token:
		return
	if not Net.tinos_pvp_host_steam(id, GameConfig.player_name):
		if _id != 0:
			_abort("Steam could not start hosting Arena.")
		return
	if _id != id or _token != payload.token:
		return
	if not Steam.setLobbyJoinable(id, true) or not Steam.setLobbyData(id, SteamLobby.MATCH_KEY, JSON.stringify(payload)):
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
	else:
		_poll_playing()


func _check_for_launch() -> void:
	var id := lobby.lobby_id
	if id == 0 or lobby.locked or Net.mode != Net.Mode.OFFLINE or not Net.steam_available():
		return
	var owner := str(Steam.getLobbyOwner(id))
	if lobby.waiting_for_round and not _waiting_owner.is_empty() and owner != _waiting_owner:
		_leave_match("The Arena host left. The match has ended.")
		return
	var raw := String(Steam.getLobbyData(id, SteamLobby.MATCH_KEY))
	var ended := String(Steam.getLobbyData(id, SteamLobby.RETURN_KEY))
	var payload := decode_launch(raw, owner, "")
	if raw.is_empty() or (not payload.is_empty() and payload.token == ended):
		if lobby.waiting_for_round:
			_waiting_owner = ""
			lobby.reopen("Back in the lobby. Ready up for another round.")
		return
	if payload.is_empty():
		_leave_match("The host announced an invalid Arena match. Rejoin the lobby to try again.")
		return
	var me := str(Steam.getSteamID())
	var players: Array = payload.players
	var included := players.any(func(player: Dictionary) -> bool: return player.id == me)
	if payload.token == _ignored_token or not included:
		if not lobby.waiting_for_round:
			_waiting_owner = owner
			lobby.reopen("Arena is in progress. You can play in the next round.", true)
		return
	if not _begin(id, payload, false):
		return
	_join.call_deferred(id, payload.token)


func _join(id: int, token: String) -> void:
	await get_tree().process_frame
	if _id == id and _token == token and not Net.tinos_pvp_join_steam(id, GameConfig.player_name) and _token == token:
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
	_return_at = 0
	rounds.arm(_token, str(Steam.getSteamID()))
	lobby.lock_match()
	_set_state("joining")
	_open_overlay()
	return true


func _poll_launch() -> void:
	if not Net.steam_available():
		_leave_match("Steam disconnected while Arena was loading.")
		return
	var present := _present_players()
	var me := str(Steam.getSteamID())
	if not present.has(me) or str(Steam.getLobbyOwner(_id)) != String(_roster[0].id):
		_leave_match("The Arena lobby or its host is no longer available.")
		return
	if not _host and String(Steam.getLobbyData(_id, SteamLobby.RETURN_KEY)) == _token:
		_back_to_lobby("The host cancelled the Arena start.", false)
		return
	var timed_out := Time.get_ticks_msec() >= _deadline
	var waiting := 0
	var loaded: Array[String] = []
	var rows: Array[String] = []
	for player: Dictionary in _roster:
		var state := _player_state(player.id, me, present)
		var label := String(STATES.get(state, "Waiting"))
		if state == "ready" and (not _host or player.id == me or player.id in _peer_accounts.values()):
			loaded.append(player.id)
		elif state != "failed" and state != "left":
			waiting += 1
			if state == "ready":
				label = "Confirming connection"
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
			_wait_for_next("You did not finish loading in time. You can play in the next round.")
			return
		_finish(allowed)
	elif Time.get_ticks_msec() >= _deadline + 10000:
		_abort("The host did not finish starting Arena in time.")


func _player_state(id: String, me: String, present: Dictionary) -> String:
	if not present.has(id) or _departed.has(id):
		return "left"
	if id == me:
		return _local_state
	var raw := String(Steam.getLobbyMemberData(_id, int(id), STATE_KEY))
	return raw.trim_prefix(_token + ":") if raw.begins_with(_token + ":") else ""


func _set_state(state: String) -> void:
	_local_state = state
	if _id != 0 and Net.steam_available():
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
	if not _ending and _id != 0 and Net.mode == Net.Mode.OFFLINE:
		_abort(reason if not reason.is_empty() else "The Arena connection was cancelled.")


func _on_session_ended(reason: String) -> void:
	if _ending or _id == 0:
		return
	if _host or reason.begins_with("Left"):
		_leave_match(reason)
	elif not _owner_is_present():
		_leave_match("The Arena host left. The match has ended.")
	elif _return_announced():
		_back_to_lobby("Back in the lobby.", false)
	elif _return_at != 0 and reason.begins_with("The host closed"):
		_back_to_lobby("Returning to the lobby...", true)
	else:
		_wait_for_next(reason + " You can play in the next round.")


func _finish(loaded: PackedStringArray) -> void:
	_complete = true
	if _host:
		arena.close_admission()
		var active_peers := {}
		for peer: int in _peer_accounts:
			if _peer_accounts[peer] in loaded:
				active_peers[peer] = _peer_accounts[peer]
			else:
				Net.kick(peer)
		var participants: Array[Dictionary] = _roster.filter(func(player: Dictionary) -> bool: return player.id in loaded)
		rounds.start(arena.rules, participants, active_peers)
	arena.loading_match = false
	_close_overlay()
	if loaded.size() < _roster.size():
		UIManager.toast("Arena started with %d of %d players. Some players could not connect or load in time." % [loaded.size(), _roster.size()], 2, 8.0)


func _abort(reason: String) -> void:
	if _host and _owner_is_present():
		_return_group(reason)
	elif not _host and _owner_is_present():
		_wait_for_next(reason + " You can play in the next round.")
	else:
		_leave_match(reason)


func retains_steam_lobby(id: int) -> bool:
	return id != 0 and id == _id and id == lobby.lobby_id


func _on_peer_ready(peer: int) -> void:
	if not _host or _id == 0 or peer == NetUtil.SERVER_ID:
		return
	var account := String(Net._steam_account_of(peer))
	if account.begins_with("steam:"):
		_peer_accounts[peer] = account.trim_prefix("steam:")


func _on_peer_left(peer: int) -> void:
	if not _host or _id == 0 or _ending or not _peer_accounts.has(peer):
		return
	_departed[_peer_accounts[peer]] = true
	_peer_accounts.erase(peer)
	if _complete:
		rounds.remove_peer(peer)


func _on_results_started() -> void:
	if _id != 0:
		_return_at = Time.get_ticks_msec() + RESULTS_MSEC


func _present_players() -> Dictionary:
	var present := {}
	for index in range(clampi(Steam.getNumLobbyMembers(_id), 0, SteamLobby.CAPACITY)):
		present[str(Steam.getLobbyMemberByIndex(_id, index))] = true
	return present


func _owner_is_present() -> bool:
	if _id == 0 or _roster.is_empty() or not Net.steam_available():
		return false
	var owner := str(Steam.getLobbyOwner(_id))
	return owner == String(_roster[0].id) and _present_players().has(str(Steam.getSteamID()))


func _return_announced() -> bool:
	return String(Steam.getLobbyData(_id, SteamLobby.RETURN_KEY)) == _token


func _poll_playing() -> void:
	if not _owner_is_present():
		_leave_match("The Arena host or Steam lobby is no longer available.")
		return
	if not _host and _return_announced():
		_back_to_lobby("Back in the lobby.", false)
		return
	if _host:
		var present := _present_players()
		for peer: int in _peer_accounts.keys():
			if not present.has(_peer_accounts[peer]):
				_on_peer_left(peer)
				Net.kick(peer)
	if _return_at > 0:
		var remaining := _return_at - Time.get_ticks_msec()
		rounds.update_return_timer(ceili(maxi(0, remaining) / 1000.0))
		if _host and remaining <= 0:
			_return_group()


func _return_group(message: String = "Back in the lobby. Ready up for another round.") -> void:
	if not _host or _ending:
		return
	if not _owner_is_present():
		_leave_match("Steam could not reopen the Arena lobby.")
		return
	var cleared_ready: bool = Steam.setLobbyData(_id, SteamLobby.READY_EPOCH_KEY, _token)
	if not cleared_ready or not Steam.setLobbyData(_id, SteamLobby.RETURN_KEY, _token):
		_leave_match("Steam could not reopen the Arena lobby.")
		return
	Steam.deleteLobbyData(_id, GO_KEY)
	Steam.deleteLobbyData(_id, SteamLobby.MATCH_KEY)
	_back_to_lobby(message, false)


func _wait_for_next(reason: String) -> void:
	_set_state("failed")
	_back_to_lobby(reason, true)


func _back_to_lobby(reason: String, wait: bool) -> void:
	_ignored_token = _token
	_waiting_owner = String(_roster[0].id) if wait else ""
	_close_transport(reason)
	lobby.reopen(reason, wait)
	lobby_requested.emit()


func _leave_match(reason: String) -> void:
	_close_transport(reason)
	_waiting_owner = ""
	_ignored_token = ""
	lobby.leave()
	_report(reason)
	lobby_requested.emit()


func _close_transport(reason: String) -> void:
	_ending = true
	if Net.is_online() or (_id != 0 and Net.steam_lobby_id == _id):
		Net.leave(reason)
	_clear_round()
	arena.finish()
	UIManager.set_cinematic(false)
	_ending = false


func _clear_round() -> void:
	_id = 0
	_token = ""
	_host = false
	_complete = false
	_return_at = 0
	_peer_accounts.clear()
	_departed.clear()
	_roster.clear()
	_shown_rows.clear()
	rounds.reset()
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
	if ids[0] != owner or (not local_id.is_empty() and not ids.has(local_id)) or rules.is_empty():
		return {}
	return {"token": token, "owner": owner, "players": roster, "rules": rules}
