class_name PlannerGrid
extends Control
## The planner table, drawn in one piece so it stays fast with hundreds of weeks (only what is on screen is drawn).
## A row can hold several VERSIONS of a rule (each with its own color); the row's "brush" is the version you paint.
##   - Left-drag across cells: paint the brush on (or off, if the first cell already has it)
##   - Shift + left-click: fill every week between the last clicked cell and this one (same row)
##   - Right-click: switch the brush on/off from this week to the LAST week
##   - Click a rule name: switch the brush to the row's next version
##   - Mouse wheel: scroll up/down, Shift + wheel: scroll sideways
##   - Row buttons: move up, move down, new version, remove version, remove row
## Rule names and week numbers stay pinned while you scroll.

signal changed          # the plan was modified (the planner saves it)
signal scrolled
signal layout_changed
signal variant_requested(entry: PlanEntry)

const ROW_H := 26
const CELL_W := 28
const SEG := 26
const BTN_W := SEG * 5
const MIN_LABEL_W := 150
const GRAB := 5
const HEADER_H := 46
const INK := Color("5b4a6b")
const EVENT_COLOR := Color("f08a4b")
const BG := Color("fff4e0")
const PALETTE := [Color("9d7bf2"), Color("f2a65a"), Color("5fbf8f"), Color("e56b8a"), Color("5aa9e6"), Color("c9a227")]
const BUTTON_TIPS := ["Move up", "Move down", "New version of this rule (replaces the older one in the weeks you paint)",
		"Remove the current version (the row keeps at least one)", "Remove the whole row (rule files are kept)"]

var plan: CampaignPlan
var employees := {}                 # employee name -> Employee
var label_w := 400.0                # width of the rule-name column (drag the divider to change it)
var left_w := 400.0 + BTN_W
var _resizing := false
var scroll_x := 0.0
var scroll_y := 0.0
var _brush := {}                    # PlanEntry -> version being painted (1-based)
var _hover := Vector2i(-1, -1)      # (row, week); week 0 = left panel
var _painting := false
var _paint_value := 0
var _last := Vector2i(-1, -1)
var _dirty := false
var _font: Font
var _fsize := 16


func _ready() -> void:
	clip_contents = true
	_font = get_theme_default_font()
	var fs := get_theme_default_font_size()
	_fsize = fs if fs > 0 else 16


func setup(p_plan: CampaignPlan, p_employees: Dictionary) -> void:
	plan = p_plan
	employees = p_employees
	refresh()


func set_brush(entry: PlanEntry, k: int) -> void:
	_brush[entry] = k
	queue_redraw()


func content_w() -> float:
	return plan.week_count * CELL_W if plan != null else 0.0


func content_h() -> float:
	return plan.entries.size() * ROW_H if plan != null else 0.0


func view_w() -> float:
	return maxf(size.x - left_w, 1.0)


func view_h() -> float:
	return maxf(size.y - HEADER_H, 1.0)


func set_scroll(x: float, y: float) -> void:
	scroll_x = clampf(x, 0.0, maxf(0.0, content_w() - view_w()))
	scroll_y = clampf(y, 0.0, maxf(0.0, content_h() - view_h()))
	queue_redraw()
	scrolled.emit()


func refresh() -> void:
	set_scroll(scroll_x, scroll_y)
	layout_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and plan != null:
		refresh()


# ------------------------------------------------------------------ data helpers
func _brush_of(entry: PlanEntry) -> int:
	var b: int = _brush.get(entry, 1)
	return clampi(b, 1, entry.variant_count())


## Why this rule can't be active that week ("" = it can).
func _blocked_rule(rule: Rule, week: int) -> String:
	if rule == null:
		return "No rule"
	for n in rule.names():
		if n == "":
			continue
		if not employees.has(n):
			return "Unknown employee: %s (no file in employees/)" % n
		var e: Employee = employees[n]
		if week < e.hire_week:
			return "%s joins in week %d" % [n, e.hire_week]
		if e.leave_week > 0 and week > e.leave_week:
			return "%s leaves after week %d" % [n, e.leave_week]
	return ""


func _has_unknown_name(entry: PlanEntry) -> bool:
	for r in entry.rules():
		if r == null:
			return true
		for n in r.names():
			if n != "" and not employees.has(n):
				return true
	return false


func _label_of(rule: Rule) -> String:
	if rule == null:
		return "(no rule)"
	return ("(event) " if rule.is_event else "") + rule.label()


func _is_event(entry: PlanEntry) -> bool:
	var r := entry.rule_at(_brush_of(entry))
	return r != null and r.is_event


func _fit(text: String, max_w: float) -> String:
	if _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _fsize).x <= max_w:
		return text
	while text.length() > 1 and _font.get_string_size(text + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, _fsize).x > max_w:
		text = text.substr(0, text.length() - 1)
	return text + "..."


func _color_of(k: int) -> Color:
	return PALETTE[(k - 1) % PALETTE.size()]


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	if plan == null or _font == null:
		return
	var first_w := maxi(1, int(scroll_x / CELL_W) + 1)
	var last_w := mini(plan.week_count, int((scroll_x + size.x - left_w) / CELL_W) + 1)
	var first_r := maxi(0, int(scroll_y / ROW_H))
	var last_r := mini(plan.entries.size() - 1, int((scroll_y + size.y - HEADER_H) / ROW_H))
	var base := _fsize * 0.35

	draw_rect(Rect2(Vector2.ZERO, size), BG)

	for r in range(first_r, last_r + 1):
		var y := HEADER_H + r * ROW_H - scroll_y
		var entry := plan.entries[r]
		var brush := _brush_of(entry)
		if r == _hover.x:
			draw_rect(Rect2(left_w, y, size.x - left_w, ROW_H), Color(1, 0.85, 0.3, 0.25))
		for w in range(first_w, last_w + 1):
			var x := left_w + (w - 1) * CELL_W - scroll_x
			var rect := Rect2(x + 1, y + 1, CELL_W - 2, ROW_H - 2)
			var k := entry.flag(w)
			var shown := entry.rule_at(k) if k > 0 else entry.rule_at(brush)
			if _blocked_rule(shown, w) != "":
				draw_rect(rect, Color("e3dcef"))
			elif k > 0:
				var kr := entry.rule_at(k)
				draw_rect(rect, EVENT_COLOR if (kr != null and kr.is_event) else _color_of(k))
			else:
				draw_rect(rect, Color("fdf8ff"))
			draw_rect(rect, Color("c9b8e8"), false, 1.0)
	for w in range(first_w, last_w + 1):
		if w > 1 and (w - 1) % 5 == 0:
			var x := left_w + (w - 1) * CELL_W - scroll_x
			draw_line(Vector2(x, HEADER_H), Vector2(x, size.y), Color(0.55, 0.45, 0.75, 0.45))
	if _hover.x >= 0 and _hover.y > 0:
		var hx := left_w + (_hover.y - 1) * CELL_W - scroll_x
		var hy := HEADER_H + _hover.x * ROW_H - scroll_y
		draw_rect(Rect2(hx, hy, CELL_W, ROW_H), INK, false, 2.0)

	# left panel (pinned)
	draw_rect(Rect2(0, 0, left_w, size.y), BG)
	for r in range(first_r, last_r + 1):
		var y := HEADER_H + r * ROW_H - scroll_y
		var entry := plan.entries[r]
		var brush := _brush_of(entry)
		if r % 2 == 1:
			draw_rect(Rect2(0, y, left_w, ROW_H), Color(0.9, 0.86, 1.0, 0.45))
		if r == _hover.x:
			draw_rect(Rect2(0, y, left_w, ROW_H), Color(1, 0.85, 0.3, 0.25))
		_draw_buttons(y, entry.variant_count() > 1)
		var br := entry.rule_at(brush)
		draw_rect(Rect2(BTN_W + 6, y + 7, 12, 12), EVENT_COLOR if (br != null and br.is_event) else _color_of(brush))
		draw_rect(Rect2(BTN_W + 6, y + 7, 12, 12), INK, false, 1.0)
		var text := _label_of(entry.rule_at(brush))
		if entry.variant_count() > 1:
			text += "  [%d/%d]" % [brush, entry.variant_count()]
		var col := Color("d94f70") if _has_unknown_name(entry) else INK
		draw_string(_font, Vector2(BTN_W + 24, y + ROW_H * 0.5 + base), _fit(text, label_w - 30),
			HORIZONTAL_ALIGNMENT_LEFT, -1, _fsize, col)
	draw_line(Vector2(left_w, 0), Vector2(left_w, size.y), INK, 1.0)

	# header (pinned): week numbers + number of active rules
	draw_rect(Rect2(left_w, 0, size.x - left_w, HEADER_H), BG)
	for w in range(first_w, last_w + 1):
		var x := left_w + (w - 1) * CELL_W - scroll_x
		if w % 5 == 0:
			draw_rect(Rect2(x + 1, 1, CELL_W - 2, HEADER_H - 2), Color("efe6ff"))
		draw_string(_font, Vector2(x, 18), str(w), HORIZONTAL_ALIGNMENT_CENTER, CELL_W, _fsize, INK)
		draw_string(_font, Vector2(x, 38), str(_count_active(w)), HORIZONTAL_ALIGNMENT_CENTER, CELL_W, _fsize, Color("9d7bf2"))
	draw_line(Vector2(0, HEADER_H), Vector2(size.x, HEADER_H), INK, 1.0)
	draw_rect(Rect2(0, 0, left_w, HEADER_H), BG)
	draw_string(_font, Vector2(BTN_W + 6, 18), "Rule (drag the divider to resize)", HORIZONTAL_ALIGNMENT_LEFT, -1, _fsize, INK)
	draw_string(_font, Vector2(BTN_W + 6, 38), "Weeks: %d" % plan.week_count, HORIZONTAL_ALIGNMENT_LEFT, -1, _fsize, Color("9d7bf2"))
	draw_line(Vector2(0, HEADER_H), Vector2(left_w, HEADER_H), INK, 1.0)


func _draw_buttons(y: float, can_remove_version: bool) -> void:
	for i in 5:
		var rect := Rect2(i * SEG + 2, y + 3, SEG - 4, ROW_H - 6)
		var fill := Color("e8dcff")
		if i == 2:
			fill = Color("b9f6ca")
		elif i == 3:
			fill = Color("ffd6a5") if can_remove_version else Color("eeeeee")
		elif i == 4:
			fill = Color("ffadad")
		draw_rect(rect, fill)
		draw_rect(rect, INK, false, 1.0)
		var c := rect.get_center()
		match i:
			0:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(6, 4), c + Vector2(-6, 4)]), INK)
			1:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, 5), c + Vector2(6, -4), c + Vector2(-6, -4)]), INK)
			2:
				draw_line(c + Vector2(-5, 0), c + Vector2(5, 0), INK, 2.0)
				draw_line(c + Vector2(0, -5), c + Vector2(0, 5), INK, 2.0)
			3:
				draw_line(c + Vector2(-5, 0), c + Vector2(5, 0), INK, 2.0)
			4:
				draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), INK, 2.0)
				draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), INK, 2.0)


func _count_active(week: int) -> int:
	var n := 0
	for e in plan.entries:
		var r := e.rule_for_week(week) if e != null else null
		if r != null and _blocked_rule(r, week) == "":
			n += 1
	return n


# ------------------------------------------------------------------ input
## (row, week) under a position. week 0 = left panel, (-1, -1) = nothing.
func _hit(pos: Vector2) -> Vector2i:
	if plan == null or pos.y < HEADER_H:
		return Vector2i(-1, -1)
	var r := int((pos.y - HEADER_H + scroll_y) / ROW_H)
	if r < 0 or r >= plan.entries.size():
		return Vector2i(-1, -1)
	if pos.x < left_w:
		return Vector2i(r, 0)
	var w := int((pos.x - left_w + scroll_x) / CELL_W) + 1
	if w < 1 or w > plan.week_count:
		return Vector2i(-1, -1)
	return Vector2i(r, w)


func _gui_input(event: InputEvent) -> void:
	if plan == null:
		return
	if event is InputEventMouseMotion:
		if _resizing:
			label_w = clampf(event.position.x - BTN_W, MIN_LABEL_W, maxf(MIN_LABEL_W, size.x - BTN_W - 120))
			left_w = label_w + BTN_W
			refresh()
			return
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if absf(event.position.x - left_w) <= GRAB else Control.CURSOR_ARROW
		var h := _hit(event.position)
		if h != _hover:
			_hover = h
			queue_redraw()
		if _painting and h.x >= 0 and h.y > 0:
			_paint_to(h)
	elif event is InputEventMouseButton:
		_on_button(event)


func _on_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			_wheel(-1, event.shift_pressed)
		MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(1, event.shift_pressed)
		MOUSE_BUTTON_WHEEL_LEFT:
			set_scroll(scroll_x - CELL_W * 3, scroll_y)
		MOUSE_BUTTON_WHEEL_RIGHT:
			set_scroll(scroll_x + CELL_W * 3, scroll_y)
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				if absf(event.position.x - left_w) <= GRAB:
					_resizing = true
					return
				_left_press(event)
			else:
				_resizing = false
				_end_paint()
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_fill_to_end(_hit(event.position))


func _wheel(dir: int, sideways: bool) -> void:
	if sideways:
		set_scroll(scroll_x + dir * CELL_W * 3, scroll_y)
	else:
		set_scroll(scroll_x, scroll_y + dir * ROW_H * 2)


func _left_press(event: InputEventMouseButton) -> void:
	var h := _hit(event.position)
	if h.x < 0:
		return
	var entry := plan.entries[h.x]
	if h.y == 0:   # left panel
		if event.position.x < BTN_W:
			match int(event.position.x / SEG):
				0: _move(h.x, -1)
				1: _move(h.x, 1)
				2: variant_requested.emit(entry)
				3: _remove_variant(entry)
				4: _remove(h.x)
		else:   # click on the name: next version
			_brush[entry] = _brush_of(entry) % entry.variant_count() + 1
			queue_redraw()
		return
	var brush := _brush_of(entry)
	if _is_event(entry):   # events: one click = one occurrence, no ranges
		_apply(h.x, h.y, 0 if entry.flag(h.y) == brush else brush)
		_end_paint()
		return
	if event.shift_pressed and _last.x == h.x and _last.y > 0:
		for w in range(mini(_last.y, h.y), maxi(_last.y, h.y) + 1):
			_apply(h.x, w, _paint_value)
		_last = h
		_end_paint()
		return
	_paint_value = 0 if entry.flag(h.y) == brush else brush
	_painting = true
	_last = h
	_apply(h.x, h.y, _paint_value)


func _paint_to(h: Vector2i) -> void:
	if h.x == _last.x and _last.y > 0:
		for w in range(mini(_last.y, h.y), maxi(_last.y, h.y) + 1):
			_apply(h.x, w, _paint_value)
	else:
		_apply(h.x, h.y, _paint_value)
	_last = h


func _end_paint() -> void:
	_painting = false
	if _dirty:
		_dirty = false
		changed.emit()


## value = version to put in that week (0 = off).
func _apply(row: int, week: int, value: int) -> void:
	var entry := plan.entries[row]
	if value > 0 and (entry.rule_at(value) == null or _blocked_rule(entry.rule_at(value), week) != ""):
		return
	if entry.flag(week) == value:
		return
	entry.set_flag(week, value)
	_dirty = true
	queue_redraw()


func _fill_to_end(h: Vector2i) -> void:
	if h.x < 0 or h.y < 1:
		return
	var entry := plan.entries[h.x]
	if _is_event(entry):
		return
	var brush := _brush_of(entry)
	var value := 0 if entry.flag(h.y) == brush else brush
	for w in range(h.y, plan.week_count + 1):
		_apply(h.x, w, value)
	_end_paint()


func _move(row: int, dir: int) -> void:
	var to := row + dir
	if to < 0 or to >= plan.entries.size():
		return
	var tmp := plan.entries[row]
	plan.entries[row] = plan.entries[to]
	plan.entries[to] = tmp
	refresh()
	changed.emit()


func _remove_variant(entry: PlanEntry) -> void:
	if entry.remove_variant(_brush_of(entry)):
		_brush[entry] = 1
		queue_redraw()
		changed.emit()


func _remove(row: int) -> void:
	_brush.erase(plan.entries[row])
	plan.entries.remove_at(row)
	_hover = Vector2i(-1, -1)
	refresh()
	changed.emit()


func _get_tooltip(at_position: Vector2) -> String:
	var h := _hit(at_position)
	if h.x < 0:
		return ""
	var entry := plan.entries[h.x]
	if h.y == 0:
		if at_position.x < BTN_W:
			return BUTTON_TIPS[int(at_position.x / SEG)]
		var lines := PackedStringArray()
		for i in entry.variant_count():
			lines.append("%d. %s" % [i + 1, _label_of(entry.rule_at(i + 1))])
		return "\n".join(lines) + ("\n(click to switch version)" if entry.variant_count() > 1 else "")
	var k := entry.flag(h.y)
	var shown := entry.rule_at(k) if k > 0 else entry.rule_at(_brush_of(entry))
	var why := _blocked_rule(shown, h.y)
	return "Week %d: %s" % [h.y, why if why != "" else _label_of(shown)]
