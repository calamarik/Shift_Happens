class_name EventUI
extends Node2D
## Small "what happened" window shown at the start of a week: the story of each rule that just appeared.
## Open event_ui.tscn to restyle it. Stories are written in the rule builder ("Story" field) or in the
## rule file's Inspector. Rules without a story don't show up here; no story at all = no window.

signal closed
signal continued   # the "keep going (endless)" button of the end screen

@onready var panel: Control = $Panel
@onready var title: Label = $Panel/Box/Title
@onready var list: RichTextLabel = $Panel/Box/List
@onready var ok_button: Button = $Panel/Box/OkButton
@onready var ok_bg: NinePatchRect = $Panel/Box/OkBg
@onready var continue_button: Button = $Panel/Box/ContinueButton
@onready var continue_bg: NinePatchRect = $Panel/Box/ContinueBg


var _pages: Array[String] = []   # one story per page
var _heading := ""
var _page := 0


func _ready() -> void:
	panel.visible = false
	continue_button.pressed.connect(func() -> void:
		panel.visible = false
		continued.emit())
	ok_button.pressed.connect(func() -> void:
		if _page + 1 < _pages.size():     # more stories to read
			_page += 1
			_render()
			return
		panel.visible = false
		closed.emit())


func is_open() -> bool:
	return panel.visible


## Opens the window if a new rule has a story, or if some rule just ended: one page per story. Returns whether it opened.
func show_week(week: int, new_rules: Array[Rule], removed_rules: Array[Rule] = []) -> bool:
	_pages = []
	for r in new_rules:
		if r.story.strip_edges() == "":
			continue
		_pages.append("%s\n\n[color=#9d7bf2]New rule: %s[/color]" % [r.story.strip_edges().replace("[", "[lb]"), r.label().replace("[", "[lb]")])
	var ended := ""
	for r in removed_rules:
		ended += "[color=#3aa86b]Back to normal:[/color] %s no longer applies.\n\n" % r.label().replace("[", "[lb]")
	if ended != "":
		_pages.append(ended)
	if _pages.is_empty():
		return false
	_heading = "Week %d" % week
	_page = 0
	_render()
	panel.visible = true
	return true


func _render() -> void:
	_buttons(false)
	var n := _pages.size()
	title.text = _heading if n == 1 else "%s  (%d/%d)" % [_heading, _page + 1, n]
	ok_button.text = "Next" if _page + 1 < n else "Got it"
	list.text = _pages[_page]
	list.scroll_to_line(0)


func _buttons(with_continue: bool) -> void:
	continue_button.visible = with_continue
	continue_bg.visible = with_continue
	ok_button.text = "Stop here" if with_continue else "Got it"
	var x := 40.0 if with_continue else 150.0
	ok_button.position.x = x
	ok_bg.position.x = x


## A plain message window; with_continue adds the "Keep going (endless)" button.
func show_text(heading: String, body: String, with_continue := false, allow_bbcode := false) -> void:
	_pages = []
	_buttons(with_continue)
	title.text = heading
	list.text = body if allow_bbcode else body.replace("[", "[lb]")
	list.scroll_to_line(0)
	panel.visible = true


## The rules that are always true, shown once when the game starts.
func show_basics() -> void:
	_pages = []
	_buttons(false)
	title.text = "How the shop works"
	list.text = "[color=#9d7bf2]Schedule[/color]\nDrag your team onto the week. A card is one 8-hour shift, and everyone must place all the shifts of their contract before the week can be validated.\n\n[color=#9d7bf2]Money[/color]\nEvery 4-hour slot with someone in the shop earns %d$ (more with a second and third person). Every day the shop opens earns %d$ more, so opening on more days pays better than long days. Each shift costs the employee's wage, and the shop's rent is paid every week.\n\n[color=#9d7bf2]Rules[/color]\nHard rules must be respected to validate the week. Soft rules (bonus) are optional: each slot where they are met earns %d$. A tick means the rule is respected right now. Hover a rule to see why not.\n\n[color=#9d7bf2]Week[/color]\nClick Next week to see the report, then validate it." % [Economy.INCOME_PER_SLOT, Economy.DAY_BONUS, Economy.BONUS_PER_SLOT]
	list.scroll_to_line(0)
	panel.visible = true
