class_name WeekHUD
extends Node2D
## Shows the current week, the active rules (new ones marked) and the "Next week" button.
## Open week_hud.tscn to move or restyle it. This is a stand-in for the future post-it.

signal next_week_requested
signal rule_clicked(rule: Rule)   # a rule of the list was clicked (the game shows its story)
signal clear_requested   # emitted only after the player confirmed in the popup

const NEW_COLOR := "#d94f70"

@onready var text: RichTextLabel = $RulesPanel/Text
@onready var next_button: Button = $NextButton
@onready var next_bg: NinePatchRect = $NextButtonBg


@onready var clear_button: Button = $ClearButton
@onready var confirm_panel: Control = $ConfirmPanel
@onready var confirm_yes: Button = $ConfirmPanel/Box/YesButton
@onready var confirm_no: Button = $ConfirmPanel/Box/NoButton


func _ready() -> void:
	next_button.pressed.connect(func() -> void: next_week_requested.emit())
	confirm_panel.visible = false
	clear_button.pressed.connect(func() -> void: confirm_panel.visible = true)
	confirm_no.pressed.connect(func() -> void: confirm_panel.visible = false)
	confirm_yes.pressed.connect(func() -> void:
		confirm_panel.visible = false
		clear_requested.emit())


func is_confirm_open() -> bool:
	return confirm_panel.visible


@onready var rows: VBoxContainer = $RulesPanel/RuleScroll/Rows
var _rows: Array[RuleRow] = []


func show_week(week: int, title: String, rules: Array[Rule], new_rules: Array[Rule], has_next: bool) -> void:
	var s := "[color=%s]Week %d[/color]" % [NEW_COLOR, week]
	if title != "":
		s += "  " + _safe(title)
	text.text = s
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	_rows.clear()
	if rules.is_empty():
		var none := Label.new()
		none.text = "No rules yet."
		none.add_theme_color_override("font_color", Color("5b4a6b"))
		rows.add_child(none)
	for r in rules:
		var row := RuleRow.new()
		rows.add_child(row)
		row.setup(r, new_rules.has(r))
		row.clicked.connect(func(clicked_rule: Rule) -> void: rule_clicked.emit(clicked_rule))
		_rows.append(row)
	next_button.disabled = false
	next_button.text = "Next week" if has_next else "Finish"
	next_bg.modulate.a = 1.0


## Live ticks: statuses = one entry per rule (same order as in show_week), each the list of reasons it isn't met.
func set_status(statuses: Array) -> void:
	for i in mini(_rows.size(), statuses.size()):
		_rows[i].set_status(statuses[i])


## Rule texts are plain sentences: stop "[" from being read as formatting.
func _safe(t: String) -> String:
	return t.replace("[", "[lb]")
