class_name RuleBuilder
extends Control
## "New rule" popup of the planner: pick WHO, then WHAT, then the details. The sentence updates live.
## The choices come from the tables below: a new kind of sentence = one line in a table
## plus one branch in _make().

signal rule_created(rule: Rule)

const INK := Color("5b4a6b")
const ALERT := Color("d94f70")

const SHOP_ACTIONS := [
	{"id": "open_hours", "text": "must be open..."},
	{"id": "closed_day", "text": "is closed on..."},
	{"id": "shop_hours", "text": "is only open..."},
	{"id": "min_open", "text": "needs at least N people whenever it's open"},
	{"id": "min_staff", "text": "needs at least N people in the shop..."},
	{"id": "min_workers", "text": "needs at least N different workers..."},
	{"id": "one_shift", "text": "nobody works two shifts in one day"},
]
const PERSON_ACTIONS := [
	{"id": "unavailable", "text": "can't work..."},
	{"id": "not_alone", "text": "can't work alone..."},
	{"id": "not_close_alone", "text": "can't close the shop alone..."},
	{"id": "not_alone_with", "text": "can't be alone with..."},
	{"id": "never_with", "text": "can't work at the same time as..."},
]
## What each choice asks for. "all" / "none" = which boxes start ticked.
const PARAMS := {
	"open_hours": {"days": "all", "hours": "all"},
	"closed_day": {"days": "none"},
	"shop_hours": {"days": "all", "hours": "all"},
	"min_open": {"number": ["How many people at least?", 2, 1, 12]},
	"min_staff": {"number": ["How many people at least?", 2, 1, 12], "days": "none", "hours": "none"},
	"min_workers": {"number": ["How many workers at least?", 3, 1, 12], "days": "all"},
	"one_shift": {},
	"unavailable": {"days": "none", "hours": "all"},
	"not_alone": {"days": "all", "hours": "all"},
	"not_close_alone": {"days": "all"},
	"not_alone_with": {"others": true},
	"never_with": {"partner": true},
}

var _employees := {}                # name -> Employee
var _title: Label
var _subject: OptionButton
var _action: OptionButton
var _params: VBoxContainer
var _preview: Label
var _story: LineEdit
var _event: CheckBox
var _create: Button
var _actions: Array = []
var _day_boxes: Array[CheckBox] = []
var _hour_boxes: Array[CheckBox] = []
var _other_boxes: Array[CheckBox] = []
var _spin: SpinBox = null
var _partner: OptionButton = null


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.2, 0.15, 0.28, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("fff9ec")
	sb.border_color = INK
	sb.set_border_width_all(2)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(700, 0)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	_title = _label("New rule")
	box.add_child(_title)
	var who_row := HBoxContainer.new()
	who_row.add_theme_constant_override("separation", 8)
	box.add_child(who_row)
	var wl := _label("Who:")
	wl.custom_minimum_size.x = 80
	who_row.add_child(wl)
	_subject = OptionButton.new()
	_subject.item_selected.connect(_on_subject)
	who_row.add_child(_subject)
	_action = OptionButton.new()
	_action.item_selected.connect(func(_i: int) -> void: _rebuild_params())
	who_row.add_child(_action)

	_params = VBoxContainer.new()
	_params.add_theme_constant_override("separation", 8)
	box.add_child(_params)

	var story_row := HBoxContainer.new()
	story_row.add_theme_constant_override("separation", 8)
	var sl := _label("Story:")
	sl.custom_minimum_size.x = 80
	story_row.add_child(sl)
	_story = LineEdit.new()
	_story.placeholder_text = "Optional: why does this change? (shown at the start of the week)"
	_story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_row.add_child(_story)
	box.add_child(story_row)
	_event = CheckBox.new()
	_event.text = "Event: only the weeks I tick (a one-off, like a visit or a closed day)"
	_event.focus_mode = Control.FOCUS_NONE
	_ink(_event)
	box.add_child(_event)

	_preview = _label("")
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_preview)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(func() -> void: visible = false)
	buttons.add_child(cancel)
	_create = Button.new()
	_create.text = "Create rule"
	_create.pressed.connect(_on_create)
	buttons.add_child(_create)


## `template`: an existing rule whose settings fill the form (used for "new version of ...").
func open(employees: Dictionary, title := "New rule", preset_who := "", template: Rule = null) -> void:
	_employees = employees
	_title.text = title
	_story.text = ""
	_event.button_pressed = template != null and template.is_event
	_subject.clear()
	_subject.add_item("The shop (everyone)")
	for n in _employees.keys():
		_subject.add_item(str(n))
	var idx := 0
	for i in _subject.item_count:
		if i > 0 and _subject.get_item_text(i) == preset_who:
			idx = i
	if template != null and template.names().size() > 0:
		for i in _subject.item_count:
			if i > 0 and _subject.get_item_text(i) == template.names()[0]:
				idx = i
	if template != null and (template is RuleMinStaff or template is RuleMinWorkersPerDay \
			or template is RuleShiftsPerWeek or template is RuleOneShiftPerDay or template is RuleOpenHours \
			or template is RuleClosedDay or template is RuleShopHours or template is RuleMinWhenOpen):
		idx = 0
	_subject.select(idx)
	_on_subject(idx)
	if template != null:
		_fill_from(template)
	visible = true


# ------------------------------------------------------------------ pre-filling from an existing rule
func _fill_from(rule: Rule) -> void:
	var id := ""
	if rule is RuleOpenHours:
		id = "open_hours"
	elif rule is RuleClosedDay:
		id = "closed_day"
	elif rule is RuleShopHours:
		id = "shop_hours"
	elif rule is RuleMinWhenOpen:
		id = "min_open"
	elif rule is RuleMinStaff:
		id = "min_staff"
	elif rule is RuleMinWorkersPerDay:
		id = "min_workers"
	elif rule is RuleShiftsPerWeek:
		id = "shifts_week"
	elif rule is RuleOneShiftPerDay:
		id = "one_shift"
	elif rule is RuleUnavailable:
		id = "unavailable"
	elif rule is RuleNotAlone:
		id = "not_close_alone" if (rule.periods == 8 and rule.text != "") else "not_alone"
	elif rule is RuleNotAloneWith:
		id = "not_alone_with"
	elif rule is RuleNeverTogether:
		id = "never_with"
	for i in _actions.size():
		if _actions[i]["id"] == id:
			_action.select(i)
	_rebuild_params()
	if _spin != null:
		if rule is RuleMinWhenOpen:
			_spin.value = rule.min_people
		elif rule is RuleMinStaff:
			_spin.value = rule.min_people
		elif rule is RuleMinWorkersPerDay:
			_spin.value = rule.min_workers
	if not _day_boxes.is_empty() and "days" in rule:
		_set_boxes(_day_boxes, rule.days)
	if not _hour_boxes.is_empty() and "periods" in rule:
		_set_boxes(_hour_boxes, rule.periods)
	if rule is RuleNotAloneWith:
		for cb in _other_boxes:
			cb.button_pressed = rule.others.has(cb.text)
	if rule is RuleNeverTogether and _partner != null:
		for i in _partner.item_count:
			if _partner.get_item_text(i) == rule.with_who:
				_partner.select(i)
	_refresh_preview()


func _set_boxes(boxes: Array[CheckBox], mask: int) -> void:
	for i in boxes.size():
		boxes[i].button_pressed = (mask >> i) & 1 == 1


# ------------------------------------------------------------------ building the form
func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", INK)
	return l


func _ink(c: Control) -> void:
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		c.add_theme_color_override(k, INK)


func _on_subject(idx: int) -> void:
	_actions = SHOP_ACTIONS if idx == 0 else PERSON_ACTIONS
	_action.clear()
	for a in _actions:
		_action.add_item(a["text"])
	_action.select(0)
	_rebuild_params()


func _subject_name() -> String:
	return "" if _subject.selected <= 0 else _subject.get_item_text(_subject.selected)


func _other_names() -> Array:
	var out := []
	for n in _employees.keys():
		if n != _subject_name():
			out.append(n)
	return out


func _rebuild_params() -> void:
	for c in _params.get_children():
		_params.remove_child(c)
		c.queue_free()
	_day_boxes.clear()
	_hour_boxes.clear()
	_other_boxes.clear()
	_spin = null
	_partner = null
	var spec: Dictionary = PARAMS[_actions[_action.selected]["id"]]
	if spec.has("number"):
		var n: Array = spec["number"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var t := _label(n[0])
		row.add_child(t)
		_spin = SpinBox.new()
		_spin.min_value = n[2]
		_spin.max_value = n[3]
		_spin.value = n[1]
		_spin.value_changed.connect(func(_v: float) -> void: _refresh_preview())
		row.add_child(_spin)
		_params.add_child(row)
	if spec.has("days"):
		_params.add_child(_check_row("Days", ScheduleInfo.DAYS, _day_boxes, spec["days"] == "all"))
	if spec.has("hours"):
		_params.add_child(_check_row("Hours", ScheduleInfo.PERIODS, _hour_boxes, spec["hours"] == "all"))
	if spec.has("others"):
		_params.add_child(_check_row("With", _other_names(), _other_boxes, false))
	if spec.has("partner"):
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 8)
		row2.add_child(_label("Who:"))
		_partner = OptionButton.new()
		for n2 in _other_names():
			_partner.add_item(str(n2))
		_partner.item_selected.connect(func(_i: int) -> void: _refresh_preview())
		row2.add_child(_partner)
		_params.add_child(row2)
	_refresh_preview()


func _check_row(title: String, names: Array, store: Array[CheckBox], checked: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var t := _label(title)
	t.custom_minimum_size.x = 80
	row.add_child(t)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	for n in names:
		var cb := CheckBox.new()
		cb.text = str(n)
		cb.button_pressed = checked
		cb.focus_mode = Control.FOCUS_NONE
		_ink(cb)
		cb.toggled.connect(func(_on: bool) -> void: _refresh_preview())
		flow.add_child(cb)
		store.append(cb)
	for pair in [["all", true], ["none", false]]:
		var b := Button.new()
		b.text = pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			for cb2 in store:
				cb2.button_pressed = pair[1])
		flow.add_child(b)
	return row


# ------------------------------------------------------------------ making the rule
func _mask(boxes: Array[CheckBox]) -> int:
	var m := 0
	for i in boxes.size():
		if boxes[i].button_pressed:
			m |= 1 << i
	return m


## {"rule": Rule} when the form is complete, {"error": String} otherwise.
func _make() -> Dictionary:
	var who := _subject_name()
	var id: String = _actions[_action.selected]["id"]
	var days := _mask(_day_boxes)
	var hours := _mask(_hour_boxes)
	var n := int(_spin.value) if _spin != null else 0
	match id:
		"open_hours":
			if days == 0 or hours == 0:
				return {"error": "Tick at least one day and one hour block."}
			var ro := RuleOpenHours.new()
			ro.days = days
			ro.periods = hours
			return {"rule": ro}
		"shop_hours":
			if days == 0 or hours == 0:
				return {"error": "Tick at least one day and one hour block."}
			var rs := RuleShopHours.new()
			rs.days = days
			rs.periods = hours
			return {"rule": rs}
		"closed_day":
			if days == 0:
				return {"error": "Tick at least one day."}
			var rc := RuleClosedDay.new()
			rc.days = days
			return {"rule": rc}
		"min_open":
			var rm := RuleMinWhenOpen.new()
			rm.min_people = n
			return {"rule": rm}
		"min_staff":
			if days == 0 or hours == 0:
				return {"error": "Tick at least one day and one hour block."}
			var r := RuleMinStaff.new()
			r.min_people = n
			r.days = days
			r.periods = hours
			return {"rule": r}
		"min_workers":
			if days == 0:
				return {"error": "Tick at least one day."}
			var r2 := RuleMinWorkersPerDay.new()
			r2.min_workers = n
			r2.days = days
			return {"rule": r2}
		"shifts_week":
			var r3 := RuleShiftsPerWeek.new()
			r3.count = 0   # 0 = each employee's own contract
			return {"rule": r3}
		"one_shift":
			return {"rule": RuleOneShiftPerDay.new()}
		"unavailable":
			if days == 0 or hours == 0:
				return {"error": "Tick at least one day and one hour block."}
			var r4 := RuleUnavailable.new()
			r4.who = who
			r4.days = days
			r4.periods = hours
			return {"rule": r4}
		"not_alone":
			if days == 0 or hours == 0:
				return {"error": "Tick at least one day and one hour block."}
			var r5 := RuleNotAlone.new()
			r5.who = who
			r5.days = days
			r5.periods = hours
			return {"rule": r5}
		"not_close_alone":
			if days == 0:
				return {"error": "Tick at least one day."}
			var r6 := RuleNotAlone.new()
			r6.who = who
			r6.days = days
			r6.periods = 8   # 18-22h
			r6.text = "%s can't close the shop alone %s" % [who, ScheduleInfo.days_phrase(days)]
			return {"rule": r6}
		"not_alone_with":
			var names: Array[String] = []
			for cb in _other_boxes:
				if cb.button_pressed:
					names.append(cb.text)
			if names.is_empty():
				return {"error": "Tick at least one person."}
			var r7 := RuleNotAloneWith.new()
			r7.who = who
			r7.others = names
			return {"rule": r7}
		"never_with":
			if _partner == null or _partner.item_count == 0:
				return {"error": "There is nobody else on the team."}
			var r8 := RuleNeverTogether.new()
			r8.who = who
			r8.with_who = _partner.get_item_text(_partner.selected)
			return {"rule": r8}
	return {"error": "Unknown choice."}


func _refresh_preview() -> void:
	if _preview == null or _actions.is_empty():
		return
	var res := _make()
	if res.has("rule"):
		_preview.text = "-> " + (res["rule"] as Rule).label()
		_preview.add_theme_color_override("font_color", INK)
		_create.disabled = false
	else:
		_preview.text = res["error"]
		_preview.add_theme_color_override("font_color", ALERT)
		_create.disabled = true


func _on_create() -> void:
	var res := _make()
	if res.has("rule"):
		visible = false
		res["rule"].story = _story.text.strip_edges()
		res["rule"].is_event = _event.button_pressed
		rule_created.emit(res["rule"])
