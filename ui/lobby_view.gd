extends JuicyWindow

signal campaign_requested
signal arena_requested
signal match_requested

const MatchRules = preload("res://mods/tinos_pvp/lobby/match_rules.gd")
const SteamLobby = preload("res://mods/tinos_pvp/lobby/steam_lobby.gd")
const STACK_WIDTH := 680.0

var lobby: SteamLobby

@onready var _sliders: Dictionary = {
	"minutes": %TimerSlider,
	"points": %PointsSlider,
	"respawn": %RespawnSlider,
}
@onready var _readouts: Dictionary = {
	"minutes": %TimerValue,
	"points": %PointsValue,
	"respawn": %RespawnValue,
}
@onready var _player_rows: Array[Node] = %Roster.get_children().filter(
	func(child: Node) -> bool: return child is PanelContainer
)


func _on_ready_configured() -> void:
	theme = UITheme.get_theme()
	resized.connect(_fit_columns)
	_fit_columns()
	_bind_action(%BackButton, close)
	_bind_action(%CampaignButton, func() -> void: campaign_requested.emit())
	_bind_action(%ExploreButton, func() -> void: arena_requested.emit())
	_bind_action(%CreateButton, lobby.create)
	_bind_action(%InviteButton, lobby.invite)
	_bind_action(%StartButton, func() -> void: match_requested.emit())
	_bind_action(%ReadyButton, lobby.toggle_ready)
	_bind_action(%LeaveButton, lobby.leave)
	for key: String in _sliders:
		var slider: HSlider = _sliders[key]
		var bounds: Vector2i = MatchRules.RANGES[key]
		slider.min_value = bounds.x
		slider.max_value = bounds.y
		slider.value_changed.connect(_set_rule.bind(key))
	lobby.changed.connect(_refresh)
	_refresh()


func _on_before_open() -> void:
	_refresh()


func pad_first() -> Control:
	return %BackButton


func _fit_columns() -> void:
	%Columns.vertical = size.x < STACK_WIDTH


func _bind_action(button: Button, callback: Callable) -> void:
	button.pressed.connect(func() -> void:
		Sfx.play_ui(&"ui_menu_click", -12.0)
		callback.call())


func _set_rule(value: float, key: String) -> void:
	lobby.set_rule(key, int(value))
	_refresh_rules()


func _refresh_rules() -> void:
	var editable := lobby.can_edit()
	for key: String in _sliders:
		var slider: HSlider = _sliders[key]
		slider.editable = editable
		slider.set_value_no_signal(lobby.rules[key])
	%TimerValue.text = "%d min" % lobby.rules.minutes
	%PointsValue.text = "%d pts" % lobby.rules.points
	%RespawnValue.text = "%d sec" % lobby.rules.respawn
	%RulesAccess.text = "Adjust the rules for your lobby." if editable else "The lobby host controls these settings."


func _refresh() -> void:
	_refresh_rules()
	var online := lobby.lobby_id != 0
	%CreateButton.visible = not online and not lobby.creating
	%CreateButton.disabled = not lobby.can_create()
	%InviteButton.visible = online and not lobby.locked
	%StartButton.visible = online and lobby.is_host() and not lobby.locked
	%StartButton.disabled = not lobby.can_start_match()
	%LobbyActions.visible = (online or lobby.creating) and not lobby.locked
	%ReadyButton.visible = online
	%LeaveButton.text = "LEAVE LOBBY" if online else "CANCEL"
	%CampaignButton.disabled = not lobby.can_open_campaign()
	%ExploreButton.disabled = online or not lobby.can_open_campaign()
	%ExploreButton.tooltip_text = "Leave the Steam lobby to explore solo." if online else "Explore Brookhatten in a temporary Arena session."
	%PlayerCount.text = "%d / %d" % [lobby.members.size(), SteamLobby.CAPACITY]
	var message := lobby.status
	if message.is_empty():
		message = "Create a Steam lobby to invite friends." if Net.steam_available() else "Open HOOD through Steam to create a lobby."
	%LobbyStatus.text = message
	_refresh_roster()


func _refresh_roster() -> void:
	%ReadyButton.text = "READY UP"
	%EmptyRoster.visible = lobby.members.is_empty()
	%EmptyRoster.text = "Waiting for players" if lobby.lobby_id != 0 else "No lobby open"
	for index in _player_rows.size():
		var row := _player_rows[index] as Control
		row.visible = index < lobby.members.size()
		if not row.visible:
			continue
		var player: Dictionary = lobby.members[index]
		var name_label := row.get_node(^"Fields/PlayerName") as Label
		var role := row.get_node(^"Fields/Role") as Label
		var state := row.get_node(^"Fields/ReadyState") as Label
		name_label.text = player.name + (" (you)" if player.local else "")
		role.visible = player.id == lobby.owner_id
		state.text = "READY" if player.ready else "WAITING"
		state.add_theme_color_override(&"font_color", UITheme.TEXT if player.ready else UITheme.TEXT_DIM)
		if player.local and player.ready:
			%ReadyButton.text = "UNREADY"
