extends Node

const State = preload("res://mods/tinos_pvp/arena/round_state.gd")
const HudScene = preload("res://mods/tinos_pvp/ui/round_hud.tscn")
const ResultsScene = preload("res://mods/tinos_pvp/ui/round_results.tscn")
const MOD_ID := "tinos_pvp"
const CHANNEL := "arena_round"
const SYNC_MSEC := 500

var _token := ""
var _state := State.new()
var _phase := State.Phase.WAITING
var _deadline := 0
var _next_sync := 0
var _self_id := ""
var _hud: CanvasLayer
var _results: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.mod_message.connect(_receive)
	set_process(false)


func arm(token: String, local_steam_id: String) -> void:
	reset()
	_token = token
	_self_id = local_steam_id
	set_process(true)


func is_armed() -> bool:
	return not _token.is_empty()


func blocks_play() -> bool:
	return is_armed() and _phase != State.Phase.LIVE


func start(rules: Dictionary, participants: Array[Dictionary]) -> void:
	if not is_armed() or not Net.is_server() or _state.phase != State.Phase.WAITING or participants.is_empty():
		return
	_state.start(Time.get_ticks_msec(), rules, participants)
	_publish()


func award_elimination(attacker_peer: int, victim_peer: int) -> void:
	if not is_armed() or not Net.is_server() or attacker_peer <= 0 or attacker_peer == victim_peer:
		return
	var before := _state.phase
	var awarded := _state.award_point(_steam_player(attacker_peer), _steam_player(victim_peer), Time.get_ticks_msec())
	if awarded or before != _state.phase:
		_publish()


func _steam_player(peer: int) -> String:
	if peer == NetUtil.SERVER_ID:
		return _self_id
	return String(Net._steam_account_of(peer)).trim_prefix("steam:")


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


func _publish() -> void:
	var now := Time.get_ticks_msec()
	_next_sync = now + SYNC_MSEC
	var snapshot := {
		"token": _token,
		"phase": _state.phase,
		"left": maxi(0, _state.deadline - now),
		"limit": _state.score_limit,
		"reason": _state.end_reason,
		"standings": _state.standings,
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
	_deadline = Time.get_ticks_msec() + maxi(0, int(snapshot.left) - travel_msec)
	if _phase == State.Phase.RESULTS:
		if previous != _phase:
			_show_results(snapshot.standings, snapshot.reason)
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


func _show_results(standings: Array, reason: String) -> void:
	if is_instance_valid(_hud):
		_hud.hide()
	UIManager.set_cinematic(true)
	_results = ResultsScene.instantiate() as CanvasLayer
	add_child(_results)
	_style(_results)
	var screen := _results.get_node(^"Screen") as Control
	screen.resized.connect(_fit_results)
	var outcome := State.verdict(standings)
	_results.get_node(^"%OutcomeTitle").text = outcome
	var detail := "Time expired."
	if reason == "score":
		detail = "The score limit was reached."
	elif outcome == "DRAW":
		detail = "Time expired with a tie for first."
	_results.get_node(^"%OutcomeDetail").text = detail
	var rows: Array[Node] = _results.get_node(^"%Standings").get_children()
	var place := 0
	var last_score := -1
	for index in mini(rows.size(), standings.size()):
		var player: Dictionary = standings[index]
		var row := rows[index] as Control
		if last_score != player.score:
			place = index + 1
			last_score = player.score
		row.get_node(^"Fields/Place").text = str(place)
		row.get_node(^"Fields/PlayerName").text = player.name + (" (you)" if player.id == _self_id else "")
		row.get_node(^"Fields/ScoreTitle").text = str(player.score)
		row.show()
	_fit_results()
	var leave := _results.get_node(^"%LeaveButton") as Button
	leave.pressed.connect(func() -> void: Net.leave("Left Arena"))


func _fit_results() -> void:
	var screen := _results.get_node(^"Screen") as Control
	var card := _results.get_node(^"%Card") as Control
	var scroll := _results.get_node(^"%StandingScroll") as ScrollContainer
	var rows := _results.get_node(^"%Standings") as VBoxContainer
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
	for layer: CanvasLayer in [_hud, _results]:
		if is_instance_valid(layer):
			layer.hide()
			layer.queue_free()
	_hud = null
	_results = null
