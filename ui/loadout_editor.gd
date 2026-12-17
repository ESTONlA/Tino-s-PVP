extends Control

signal back_requested

const Catalog = preload("res://mods/tinos_pvp/loadouts/catalog.gd")
const Library = preload("res://mods/tinos_pvp/loadouts/library.gd")
const SteamLobby = preload("res://mods/tinos_pvp/lobby/steam_lobby.gd")
const ItemPreview = preload("res://mods/tinos_pvp/ui/item_preview.gd")
const NEW := -1

var lobby: SteamLobby
var _editing := 0

var _cards: Dictionary
var _selectors: Dictionary = {}


func configure() -> void:
	_cards = {"primary": %Primary, "secondary": %Secondary, "throwable": %Throwable}
	_fit_columns()
	resized.connect(_fit_columns)
	for slot: String in Catalog.SLOTS:
		var card: Control = _cards[slot]
		var selector := card.get_node(^"%Picker") as OptionButton
		card.get_node(^"%ModelViewport").set_script(ItemPreview)
		_selectors[slot] = selector
		_bind(card.get_node(^"%Surface"), selector.show_popup)
		if slot == "throwable":
			_add_option(selector, "")
		for id: String in Catalog.options(slot):
			_add_option(selector, id)
		selector.item_selected.connect(_equipment_changed.bind(slot))
	%LoadoutName.text_changed.connect(func(_value: String) -> void: _refresh_actions())
	%SavedLoadouts.item_selected.connect(_show_kit)
	_bind(%BackButton, func() -> void: back_requested.emit())
	_bind(%NewButton, func() -> void: _show_kit(NEW))
	_bind(%SaveButton, _save)
	_bind(%EquipButton, _equip)
	_bind(%DeleteButton, func() -> void: %DeleteConfirm.popup_centered())
	%DeleteConfirm.confirmed.connect(_delete)


func open_editor() -> void:
	_refresh_list()
	_show_kit(lobby.loadouts.selected)
	%Message.text = lobby.loadouts.message
	show()
	%NewButton.grab_focus()


func back_button() -> Control:
	return %BackButton


func _fit_columns() -> void:
	%Columns.vertical = size.x < 670


func _bind(button: Button, action: Callable) -> void:
	button.pressed.connect(func() -> void:
		Sfx.play_ui(&"ui_menu_click", -12.0)
		if not lobby.locked:
			action.call())


func _add_option(selector: OptionButton, id: String) -> void:
	selector.add_item(Catalog.item_label(id))
	selector.set_item_metadata(selector.item_count - 1, id)


func _equipment_changed(_index: int, slot: String) -> void:
	_update_artwork(slot)
	_refresh_actions()


func _update_artwork(slot: String) -> void:
	var card: Control = _cards[slot]
	var selector: OptionButton = _selectors[slot]
	var selected: Variant = selector.get_selected_metadata()
	var id := StringName(selected) if selected is String else &""
	var viewport := card.get_node(^"%ModelViewport") as ItemPreview
	var texture: Texture2D = null
	if viewport.show_item(id):
		texture = viewport.get_texture()
	elif id != &"":
		texture = ItemDB.icon(id)
	card.get_node(^"%Artwork").texture = texture
	card.get_node(^"%Empty").visible = texture == null


func _refresh_list() -> void:
	var library := lobby.loadouts
	%SavedLoadouts.clear()
	for index in library.loadouts.size() + 1:
		var kit := library.kit_at(index)
		var label: String = kit.name
		if index == library.selected:
			label += "  [EQUIPPED]"
		%SavedLoadouts.add_item(label)
		%SavedLoadouts.set_item_tooltip(index, Catalog.summary(kit))
	%ActiveLoadout.text = "Equipped: " + String(library.kit_at(library.selected).name)
	%NewButton.disabled = library.loadouts.size() >= Library.LIMIT


func _show_kit(index: int) -> void:
	var library := lobby.loadouts
	_editing = index
	var kit := library.kit_at(index)
	if index == NEW:
		kit.name = "Loadout %d" % (library.loadouts.size() + 1)
		%SavedLoadouts.deselect_all()
	else:
		%SavedLoadouts.select(index)
	%LoadoutName.text = kit.name
	%LoadoutName.editable = index != 0
	for slot: String in Catalog.SLOTS:
		var selector: OptionButton = _selectors[slot]
		for item in selector.item_count:
			if selector.get_item_metadata(item) == kit[slot]:
				selector.select(item)
				break
		selector.disabled = index == 0
		_cards[slot].get_node(^"%Surface").disabled = index == 0
		_update_artwork(slot)
	%Message.text = ""
	_refresh_actions()
	if index == NEW:
		%LoadoutName.grab_focus()
		%LoadoutName.select_all()


func _draft() -> Dictionary:
	var kit := {"name": %LoadoutName.text}
	for slot: String in Catalog.SLOTS:
		var selector: OptionButton = _selectors[slot]
		kit[slot] = selector.get_selected_metadata()
	return kit


func _refresh_actions() -> void:
	var library := lobby.loadouts
	var kit := Catalog.validate(_draft())
	var changed := _editing == NEW or kit != library.kit_at(_editing)
	%SaveButton.visible = _editing != 0
	%SaveButton.disabled = kit.is_empty() or not changed
	%DeleteButton.visible = _editing > 0
	%EquipButton.visible = _editing >= 0
	%EquipButton.disabled = changed or _editing == library.selected


func _save() -> void:
	var library := lobby.loadouts
	var previous := library.kit_at(library.selected)
	if library.save_kit(_editing, _draft()):
		_commit(previous, library.selected, "Loadout saved and equipped.")
	else:
		%Message.text = library.message


func _equip() -> void:
	var library := lobby.loadouts
	var previous := library.kit_at(library.selected)
	if library.select(_editing):
		_commit(previous, library.selected, "Loadout equipped.")
	else:
		%Message.text = library.message


func _delete() -> void:
	if lobby.locked:
		return
	var library := lobby.loadouts
	var previous := library.kit_at(library.selected)
	if library.remove(_editing):
		_commit(previous, library.selected, "Loadout deleted.")
	else:
		%Message.text = library.message


func _commit(previous: Dictionary, index: int, message: String) -> void:
	_refresh_list()
	_show_kit(index)
	%Message.text = message
	lobby.loadout_changed(previous)
