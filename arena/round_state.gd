extends RefCounted

const COUNTDOWN_MSEC := 3000

enum Phase { WAITING, COUNTDOWN, LIVE, RESULTS }

var phase := Phase.WAITING
var deadline := 0
var score_limit := 0
var end_reason := ""
var standings: Array[Dictionary] = []
var _duration := 0


func start(now: int, rules: Dictionary, participants: Array[Dictionary]) -> void:
	phase = Phase.COUNTDOWN
	deadline = now + COUNTDOWN_MSEC
	_duration = int(rules.minutes) * 60000
	score_limit = int(rules.points)
	end_reason = ""
	standings.clear()
	for player: Dictionary in participants:
		standings.append({"id": player.id, "name": player.name, "score": 0})


func advance(now: int) -> bool:
	var before := phase
	if phase == Phase.COUNTDOWN and now >= deadline:
		phase = Phase.LIVE
		deadline += _duration
	if phase == Phase.LIVE and now >= deadline:
		_finish("time")
	return phase != before


func award_point(player_id: String, victim_id: String, now: int) -> bool:
	advance(now)
	if phase != Phase.LIVE or player_id.is_empty() or player_id == victim_id:
		return false
	var scorer := _entry(player_id)
	if scorer.is_empty() or _entry(victim_id).is_empty():
		return false
	scorer.score += 1
	standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.score > b.score if a.score != b.score else a.id < b.id)
	if scorer.score >= score_limit:
		_finish("score")
	return true


func _entry(player_id: String) -> Dictionary:
	for player: Dictionary in standings:
		if player.id == player_id:
			return player
	return {}


func _finish(reason: String) -> void:
	phase = Phase.RESULTS
	end_reason = reason


static func verdict(entries: Array) -> String:
	if entries.is_empty():
		return "ROUND COMPLETE"
	if entries.size() > 1 and entries[0].score == entries[1].score:
		return "DRAW"
	return "%s WINS" % entries[0].name


static func remaining_seconds(deadline_msec: int, now: int) -> int:
	return ceili(maxi(0, deadline_msec - now) / 1000.0)
