extends Node

const SteamLobby = preload("res://mods/tinos_pvp/lobby/steam_lobby.gd")
const LobbyView = preload("res://mods/tinos_pvp/ui/lobby_view.gd")
const LobbyScene = preload("res://mods/tinos_pvp/ui/lobby_view.tscn")
const ArenaSession = preload("res://mods/tinos_pvp/arena/arena_session.gd")
const ArenaMatch = preload("res://mods/tinos_pvp/arena/arena_match.gd")
const RoundController = preload("res://mods/tinos_pvp/arena/round_controller.gd")
const WINDOW_ID := &"tinos_pvp_lobby"
const MOD_ID := &"tinos_pvp"

var _hood
var _lobby: SteamLobby
var _arena: ArenaSession
var _match: ArenaMatch
var _view: LobbyView
var _open_on_title := false


func _mod_init(api, _manifest: Dictionary) -> void:
	_hood = api
	_lobby = SteamLobby.new()
	add_child(_lobby)
	_arena = ArenaSession.new()
	add_child(_arena)
	var rounds := RoundController.new()
	rounds.arena = _arena
	add_child(rounds)
	_match = ArenaMatch.new()
	_match.arena = _arena
	_match.lobby = _lobby
	_match.rounds = rounds
	add_child(_match)
	_match.lobby_requested.connect(_open_lobby_on_title)
	Net.session_started.connect(_on_game_started)
	Engine.set_meta(MOD_ID, self)
	Engine.set_meta(&"tinos_pvp_round", rounds)
	set_process(false)


func _process(_delta: float) -> void:
	if not _open_on_title:
		return
	var title := UIManager.find_window(&"main_menu")
	if title != null and title.is_open:
		_open_on_title = false
		set_process(false)
		UIManager.close(&"menu_play")
		open_lobby()


func _exit_tree() -> void:
	if is_instance_valid(_view):
		_view.queue_free()
	if Engine.get_meta(MOD_ID, null) == self:
		Engine.remove_meta(MOD_ID)
		Engine.remove_meta(&"tinos_pvp_round")


func open_lobby() -> void:
	if not is_instance_valid(_view):
		var title := UIManager.find_window(&"main_menu")
		if title == null:
			return
		var scene := LobbyScene.instantiate() as Control
		scene.set_script(LobbyView)
		_view = scene as LobbyView
		_view.window_id = WINDOW_ID
		_view.exclusive = false
		_view.dither_background = false
		_view.lobby = _lobby
		_view.campaign_requested.connect(_open_campaign)
		_view.arena_requested.connect(_explore_arena)
		_view.match_requested.connect(_match.start)
		title.get_parent().add_child(_view)
	UIManager.open(WINDOW_ID)


func accept_steam_lobby(lobby_id: int) -> bool:
	if not _lobby.accept_join(lobby_id):
		return false
	_open_lobby_on_title()
	return true


func keeps_steam_lobby(lobby_id: int) -> bool:
	return _match.retains_steam_lobby(lobby_id)


func _open_lobby_on_title() -> void:
	_open_on_title = true
	set_process(true)


func _open_campaign() -> void:
	_lobby.leave()
	_view.close_immediate()
	UIManager.open(&"menu_play")


func _explore_arena() -> void:
	if _lobby.lobby_id != 0 or not _lobby.can_open_campaign():
		return
	if not _arena.explore():
		_hood.ui.toast(Net.last_error if not Net.last_error.is_empty() else "Could not open Arena.", 2)


func _on_game_started() -> void:
	_open_on_title = false
	set_process(false)
	if not _lobby.locked:
		_lobby.leave()
	if is_instance_valid(_view):
		_view.close_immediate()
