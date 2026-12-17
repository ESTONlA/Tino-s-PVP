extends Node

signal results_started
signal return_requested
signal leave_requested

const State = preload("res://mods/tinos_pvp/arena/round_state.gd")
const HudScene = preload("res://mods/tinos_pvp/ui/round_hud.tscn")
const ResultsScene = preload("res://mods/tinos_pvp/ui/round_results.tscn")
const MOD_ID := "tinos_pvp"
const CHANNEL := "arena_round"
const SYNC_MSEC := 500
const RESPAWN_RETRY_MSEC := 250

var arena
var _token := ""
var _state := State.new()
var _phase := State.Phase.WAITING
var _deadline := 0
var _next_sync := 0
var _self_id := ""
var _hud: CanvasLayer
var _results: CanvasLayer
var _scoreboard: CanvasLayer
var _peer_ids: Dictionary = {}
var _respawns: Dictionary = {}
var _respawn_delay := 0
var _local_respawn_deadline := -1
var _departure := {}
var _seen_departure := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.mod_message.connect(_receive)
	set_process(false)
	set_physics_process(false)


func arm(token: String, local_steam_id: String) -> void:
	reset()
	_token = token
	_self_id = local_steam_id
	set_process(true)
	set_physics_process(true)


func is_armed() -> bool:
	return not _token.is_empty()


func blocks_play() -> bool:
	if not is_armed():
		return false
	return _phase != State.Phase.LIVE or (Net.is_server() and Time.get_ticks_msec() >= _state.deadline)


func start(rules: Dictionary, participants: Array[Dictionary], peer_ids: Dictionary = {}) -> void:
	if not is_armed() or not Net.is_server() or _state.phase != State.Phase.WAITING or participants.is_empty():
		return
	_peer_ids = peer_ids.duplicate()
	_peer_ids[NetUtil.SERVER_ID] = _self_id
	_respawn_delay = int(rules.respawn) * 1000
	_state.start(Time.get_ticks_msec(), rules, participants)
	_publish()


func record_death(victim: Player, attacker_peer: int) -> void:
	if not is_armed() or not Net.is_server() or _respawns.has(victim.peer_id):
		return
	var now := Time.get_ticks_msec()
	var before := _state.phase
	var recorded := _state.record_death(_steam_player(attacker_peer), _steam_player(victim.peer_id), now)
	if recorded and _state.phase == State.Phase.LIVE:
		_respawns[victim.peer_id] = {"player": weakref(victim), "at": now + _respawn_delay, "try_at": now + _respawn_delay}
	if recorded or before != _state.phase:
		_publish()


func _steam_player(peer: int) -> String:
	return String(_peer_ids.get(peer, ""))


func remove_peer(peer: int) -> void:
	var id := _steam_player(peer)
	_peer_ids.erase(peer)
	_respawns.erase(peer)
	if id.is_empty():
		return
	for player: Dictionary in _state.standings:
		if player.id == id and _state.remove_player(id):
			_departure = {"sequence": int(_departure.get("sequence", 0)) + 1, "name": player.name}
			_publish()
			return


func _physics_process(_delta: float) -> void:
	if not Net.is_server() or _state.phase != State.Phase.LIVE or WorldRuntime.current == null:
		return
	var now := Time.get_ticks_msec()
	if now >= _state.deadline:
		return
	var changed := false
	for peer: int in _respawns.keys():
		var pending: Dictionary = _respawns[peer]
		if now < int(pending.try_at):
			continue
		var player := pending.player.get_ref() as Player
		if not is_instance_valid(player) or not player.is_dead():
			_respawns.erase(peer)
			changed = true
			continue
		var pose: Dictionary = arena.spawn_pose(WorldRuntime.current, peer)
		if pose.is_empty():
			pending.try_at = now + RESPAWN_RETRY_MSEC
			continue
		player.respawn_at(pose.pos, pose.yaw)
		_respawns.erase(peer)
		changed = true
	if changed:
		_publish()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if Net.is_server() and _state.phase != State.Phase.WAITING and _state.phase != State.Phase.RESULTS:
		if _state.advance(now) or now >= _next_sync:
			_publish()
	if is_instance_valid(_hud):
		var seconds := State.remaining_seconds(_deadline, now)
		if _phase == State.Phase.COUNTDOWN:
			_hud.get_node(^"%CountdownTitle").text = str(seconds) if seconds > 0 else "GO"
		elif _phase == State.Phase.LIVE:
			_hud.get_node(^"%ClockTitle").text = "%02d:%02d" % [seconds / 60, seconds % 60]
			_show_respawn_time(now)
	if is_instance_valid(_scoreboard):
		_scoreboard.visible = _phase == State.Phase.LIVE and Input.is_physical_key_pressed(KEY_F7)


func _publish() -> void:
	var now := Time.get_ticks_msec()
	_next_sync = now + SYNC_MSEC
	var respawns := {}
	for peer: int in _respawns:
		respawns[_steam_player(peer)] = maxi(0, int(_respawns[peer].at) - now)
	var snapshot := {
		"token": _token,
		"phase": _state.phase,
		"left": maxi(0, _state.deadline - now),
		"limit": _state.score_limit,
		"reason": _state.end_reason,
		"standings": _state.standings,
		"respawns": respawns,
		"departure": _departure,
	}
	_present(snapshot, 0)
	Net.send_mod_message(0, MOD_ID, CHANNEL, snapshot)


func _receive(sender: int, mod_id: String, channel: String, data: Variant) -> void:
	if not is_armed() or Net.is_server() or sender != NetUtil.SERVER_ID or mod_id != MOD_ID or channel != CHANNEL:
		return
	if not data is Dictionary or data.get("token") != _token:
		return
	var phase := int(data.get("phase", State.Phase.WAITING))
	if phase < _phase or phase < State.Phase.COUNTDOWN or phase > State.Phase.RESULTS:
		return
	var half_ping := clampi(Net.peer_ping(Net.local_id()) / 2, 0, 1000)
	_present(data, half_ping)


func _present(snapshot: Dictionary, travel_msec: int) -> void:
	var previous := _phase
	_phase = int(snapshot.phase)
	var now := Time.get_ticks_msec()
	_deadline = now + maxi(0, int(snapshot.left) - travel_msec)
	var respawns: Dictionary = snapshot.get("respawns", {})
	_local_respawn_deadline = now + maxi(0, int(respawns[_self_id]) - travel_msec) if respawns.has(_self_id) else -1
	var departure: Dictionary = snapshot.get("departure", {})
	var sequence := int(departure.get("sequence", 0))
	if sequence > _seen_departure:
		_seen_departure = sequence
		UIManager.toast("%s disconnected. The round continues." % departure.name, 2, 4.0)
	if _phase == State.Phase.RESULTS:
		if previous != _phase:
			_show_results(snapshot.standings, snapshot.reason)
			results_started.emit()
		return
	if not is_instance_valid(_hud):
		_hud = HudScene.instantiate() as CanvasLayer
		add_child(_hud)
		_style(_hud)
	if previous != _phase:
		UIManager.set_cinematic(_phase != State.Phase.LIVE)
		_hud.get_node(^"%Countdown").visible = _phase == State.Phase.COUNTDOWN
		_hud.get_node(^"%Clock").visible = _phase == State.Phase.LIVE
	var points := 0
	for player: Dictionary in snapshot.standings:
		if player.id == _self_id:
			points = player.score
			break
	_hud.get_node(^"%ScoreHint").text = "%d / %d PTS" % [points, snapshot.limit]
	if _phase == State.Phase.LIVE:
		_show_respawn_time(now)
		if not is_instance_valid(_scoreboard):
			_scoreboard = ResultsScene.instantiate() as CanvasLayer
			_scoreboard.hide()
			add_child(_scoreboard)
			_style(_scoreboard)
			var screen := _scoreboard.get_node(^"Screen") as Control
			screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
			screen.resized.connect(_fit_table.bind(_scoreboard))
			for path: NodePath in [^"%Caption", ^"%OutcomeTitle", ^"%OutcomeDetail", ^"%Actions"]:
				_scoreboard.get_node(path).hide()
			_scoreboard.get_node(^"%TableTitle").text = "FREE FOR ALL"
		_fill_table(_scoreboard, snapshot.standings)


func _show_respawn_time(now: int) -> void:
	var respawn := _hud.get_node(^"%Respawn") as Control
	respawn.visible = _local_respawn_deadline >= 0
	if respawn.visible:
		var remaining := State.remaining_seconds(_local_respawn_deadline, now)
		_hud.get_node(^"%RespawnTime").text = str(remaining) if remaining > 0 else "Finding a clear spawn"


func _show_results(standings: Array, reason: String) -> void:
	if is_instance_valid(_hud):
		_hud.hide()
	if is_instance_valid(_scoreboard):
		_scoreboard.hide()
	UIManager.set_cinematic(true)
	_results = ResultsScene.instantiate() as CanvasLayer
	add_child(_results)
	_style(_results)
	var screen := _results.get_node(^"Screen") as Control
	screen.resized.connect(_fit_table.bind(_results))
	var outcome := State.verdict(standings)
	_results.get_node(^"%OutcomeTitle").text = outcome
	var detail := "Time expired."
	if reason == "score":
		detail = "The score limit was reached."
	elif outcome == "DRAW":
		detail = "Time expired with a tie for first."
	_results.get_node(^"%OutcomeDetail").text = detail
	_fill_table(_results, standings)
	var leave := _results.get_node(^"%LeaveButton") as Button
	leave.pressed.connect(func() -> void: leave_requested.emit())
	var back := _results.get_node(^"%ReturnButton") as Button
	back.visible = Net.is_server()
	back.pressed.connect(func() -> void: return_requested.emit())


func update_return_timer(seconds: int) -> void:
	if is_instance_valid(_results):
		_results.get_node(^"%ReturnStatus").text = "BACK TO LOBBY IN %d" % seconds


func _fill_table(layer: CanvasLayer, standings: Array) -> void:
	var rows: Array[Node] = layer.get_node(^"%Standings").get_children()
	var place := 0
	var last_score := -1
	for index in rows.size():
		var row := rows[index] as Control
		row.visible = index < standings.size()
		if not row.visible:
			continue
		var player: Dictionary = standings[index]
		if last_score != player.score:
			place = index + 1
			last_score = player.score
		row.get_node(^"Fields/Place").text = str(place)
		row.get_node(^"Fields/PlayerName").text = player.name + (" (you)" if player.id == _self_id else "")
		row.get_node(^"Fields/ScoreTitle").text = str(player.score)
		row.get_node(^"Fields/Eliminations").text = str(player.get("eliminations", 0))
		row.get_node(^"Fields/Deaths").text = str(player.get("deaths", 0))
	_fit_table(layer)


func _fit_table(layer: CanvasLayer) -> void:
	var screen := layer.get_node(^"Screen") as Control
	var card := layer.get_node(^"%Card") as Control
	var scroll := layer.get_node(^"%StandingScroll") as ScrollContainer
	var rows := layer.get_node(^"%Standings") as VBoxContainer
	card.custom_minimum_size.x = clampf(screen.size.x - 32.0, 280.0, 640.0)
	scroll.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, maxf(64.0, screen.size.y - 300.0))


func _style(layer: CanvasLayer) -> void:
	var screen := layer.get_node(^"Screen") as Control
	screen.theme = UITheme.get_theme()
	UITheme.apply_tree(screen)


func reset() -> void:
	_token = ""
	_self_id = ""
	_phase = State.Phase.WAITING
	_state = State.new()
	set_process(false)
	set_physics_process(false)
	_peer_ids.clear()
	_respawns.clear()
	_departure.clear()
	_seen_departure = 0
	_local_respawn_deadline = -1
	for layer: CanvasLayer in [_hud, _results, _scoreboard]:
		if is_instance_valid(layer):
			layer.hide()
			layer.queue_free()
	_hud = null
	_results = null
	_scoreboard = null
