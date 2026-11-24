class_name RuleRow
extends HBoxContainer
## One line of the rules list: a tick box (live), the rule sentence, and a tooltip.
## Hard rules are written in the normal color, soft rules (optional bonus) in teal with "(bonus)".

const INK := Color("5b4a6b")
const SOFT := Color("2a8f86")
const NEW_COLOR := Color("d94f70")
const EVENT_COLOR := Color("d98a2b")

signal clicked(rule: Rule)

var rule: Rule
var _tick: TickBox
var _ok := false


class TickBox extends Control:
	var ok := false
	var tint := Color("5b4a6b")

	func _init() -> void:
		custom_minimum_size = Vector2(14, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(1, 2, 12, 12), Color("fffaf0"))
		draw_rect(Rect2(1, 2, 12, 12), tint, false, 1.0)
		if ok:
			draw_line(Vector2(3, 8), Vector2(6, 11), Color("3aa86b"), 2.0)
			draw_line(Vector2(6, 11), Vector2(11, 4), Color("3aa86b"), 2.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(rule)


func setup(p_rule: Rule, is_new: bool) -> void:
	rule = p_rule
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_constant_override("separation", 4)
	var soft := rule.is_soft()
	_tick = TickBox.new()
	_tick.tint = SOFT if soft else INK
	add_child(_tick)
	if is_new:
		var n := Label.new()
		n.text = "NEW"
		n.add_theme_color_override("font_color", NEW_COLOR)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(n)
	if rule.is_event:
		var ev := Label.new()
		ev.text = "EVENT"
		ev.add_theme_color_override("font_color", EVENT_COLOR)
		ev.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ev)
	var l := Label.new()
	l.text = rule.label() + (" (bonus)" if soft else "")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", SOFT if soft else INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	set_status([])


## msgs = why the rule is not met right now (empty = met).
func set_status(msgs: Array) -> void:
	_ok = msgs.is_empty()
	_tick.ok = _ok
	_tick.queue_redraw()
	var tip: String
	if rule.is_soft():
		tip = rule.soft_tip()
	else:
		tip = "Hard rule: it must be respected to validate the week."
	if rule.is_event:
		tip = "Event: it only applies this week.\n" + tip
	if _ok:
		tip += "\n\nRespected right now."
	else:
		tip += "\n\nNot respected yet:"
		for i in mini(msgs.size(), 4):
			tip += "\n- " + str(msgs[i])
		if msgs.size() > 4:
			tip += "\n- and %d more..." % (msgs.size() - 4)
	tooltip_text = tip + "\n\nClick to read why this rule exists."
