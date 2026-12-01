"""Generator for main.tscn (and, only with --card, shift_card.tscn).

It creates the scene with real nodes (cells, headers, labels, tray...).
After that, edit the scenes in the Godot editor. Re-running it OVERWRITES main.tscn,
so only do it to start the layout over.

    python3 tools/build_scene.py          # main.tscn only
    python3 tools/build_scene.py --card   # main.tscn + shift_card.tscn
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# ---- layout at the 640x360 base resolution --------------------------------
SCREEN = (960, 540)
COLS, ROWS = 7, 4
COL_W, ROW_H = 112, 52          # one day column / one 4h period
COL_GAP = 8                    # empty space between two day columns
COL_PITCH = COL_W + COL_GAP    # distance from one column to the next
GRID_W = COLS * COL_W + (COLS - 1) * COL_GAP        # 624
GRID_H = ROWS * ROW_H                               # 160
LANES = 4
LANE_W = COL_W // LANES        # 21
PAD = (2, 2)
CARD = (LANE_W - 2 * PAD[0], ROW_H * 2 - 2 * PAD[1])   # 24 x 100
PANEL_PAD = 8                  # margin between the board frame and what is inside it
HOUR_W = 22                    # room for the hour labels left of the grid
HEADER_H = 20                  # room for the day headers above the grid
BOARD_PANEL_W = PANEL_PAD + HOUR_W + GRID_W + PANEL_PAD            # 662
BOARD_PANEL_H = HEADER_H + PANEL_PAD + GRID_H + PANEL_PAD + 2      # 198
GRID = ((SCREEN[0] - BOARD_PANEL_W) // 2 + PANEL_PAD + HOUR_W, 14 + PANEL_PAD + HEADER_H)   # (59, 42)
TRAY = (GRID[0] - HOUR_W - PANEL_PAD + 8, 300)   # tray frame lines up with the board frame, cards start 8px inside it
TRAY_STEP = 30

DAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
DAY_COLORS = ["ffadad", "ffd6a5", "fdf08a", "caffbf", "9bf6ff", "a0c4ff", "bdb2ff"]
EMPLOYEES = [("Sarah", "bunny", "ffb5d0"), ("Jenny", "cat", "c8b6ff"), ("David", "bear", "ffd6a5"),
             ("Nigel", "chick", "fdf08a"), ("Marc", "fox", "ffb38a"), ("Clara", "frog", "b9f6ca")]
HOURS = [6, 10, 14, 18, 22]
TEXT = "5b4a6b"


def col(h):
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return "Color(%.4f, %.4f, %.4f, 1)" % (r, g, b)


def ctrl(x, y, w, h):
    return ("layout_mode = 0\noffset_left = %s\noffset_top = %s\noffset_right = %s\noffset_bottom = %s\n"
            "mouse_filter = 2\n" % (x, y, x + w, y + h))


def label(name, parent, x, y, w, h, text, align=1, valign=1, wrap=False):
    s = '[node name="%s" type="Label" parent="%s"]\n' % (name, parent)
    s += ctrl(x, y, w, h)
    s += 'theme_override_colors/font_color = %s\n' % col(TEXT)
    s += 'text = "%s"\n' % text
    s += "horizontal_alignment = %d\nvertical_alignment = %d\n" % (align, valign)
    if wrap:
        s += "autowrap_mode = 3\n"
    return s + "\n"


def patch(name, parent, tex_id, x, y, w, h, margin, tint=None):
    s = '[node name="%s" type="NinePatchRect" parent="%s"]\n' % (name, parent)
    s += ctrl(x, y, w, h)
    s += 'texture = ExtResource("%s")\n' % tex_id
    s += "patch_margin_left = %d\npatch_margin_top = %d\npatch_margin_right = %d\npatch_margin_bottom = %d\n" % ((margin,) * 4)
    if tint:
        s += "self_modulate = %s\n" % col(tint)
    return s + "\n"


def node2d(name, parent, x=None, y=None):
    s = '[node name="%s" type="Node2D" parent="%s"]\n' % (name, parent)
    if x is not None:
        s += "position = Vector2(%s, %s)\n" % (x, y)
    return s + "\n"


def build_main():
    ext = [
        ("1_main", "Script", "res://main.gd"),
        ("2_bg", "Texture2D", "res://assets/textures/bg_tile.png"),
        ("3_cella", "Texture2D", "res://assets/textures/cell_a.png"),
        ("4_cellb", "Texture2D", "res://assets/textures/cell_b.png"),
        ("5_header", "Texture2D", "res://assets/textures/header.png"),
        ("6_panel", "Texture2D", "res://assets/textures/panel.png"),
        ("7_card", "PackedScene", "res://shift_card.tscn"),
    ]
    s = "[gd_scene load_steps=%d format=3]\n\n" % (len(ext) + 1)
    for i, t, p in ext:
        s += '[ext_resource type="%s" path="%s" id="%s"]\n' % (t, p, i)
    s += '\n[node name="Main" type="Node2D"]\nscript = ExtResource("1_main")\n\n'

    # background
    s += '[node name="Background" type="TextureRect" parent="."]\n' + ctrl(0, 0, SCREEN[0], SCREEN[1])
    s += 'texture = ExtResource("2_bg")\nexpand_mode = 1\nstretch_mode = 1\n\n'

    # board = origin of the grid. Cells/headers/hours are children, positions are relative to it.
    s += node2d("Board", ".", GRID[0], GRID[1])
    s += patch("BoardPanel", "Board", "6_panel", -(HOUR_W + PANEL_PAD), -(HEADER_H + PANEL_PAD),
               BOARD_PANEL_W, BOARD_PANEL_H, 4, "d9c9f5")
    s += node2d("Cells", "Board")
    for d in range(COLS):
        for r in range(ROWS):
            tex = "3_cella" if (d + r) % 2 == 0 else "4_cellb"
            s += patch("Cell_%d_%d" % (d, r), "Board/Cells", tex, d * COL_PITCH, r * ROW_H, COL_W, ROW_H, 3)
    s += node2d("DayHeaders", "Board")
    for d in range(COLS):
        n = "Header_" + DAYS[d]
        s += patch(n, "Board/DayHeaders", "5_header", d * COL_PITCH + 2, -20, COL_W - 4, 18, 4, DAY_COLORS[d])
        s += label("Label", "Board/DayHeaders/" + n, 0, 0, COL_W - 4, 18, DAYS[d])
    s += node2d("HourLabels", "Board")
    for i, h in enumerate(HOURS):
        n = "Hour_%d" % h
        s += patch(n, "Board/HourLabels", "6_panel", -22, i * ROW_H - 9, 21, 18, 4, "e8dcff")
        s += label("Label", "Board/HourLabels/" + n, 0, 0, 21, 18, "%d" % h)

    # overlay: lane separators + snap preview (drawn by main.gd)
    s += node2d("Overlay", ".")

    # tray
    s += node2d("Tray", ".", TRAY[0], TRAY[1])
    tray_w = (len(EMPLOYEES) - 1) * TRAY_STEP + CARD[0] + 16
    s += patch("TrayPanel", "Tray", "6_panel", -8, -26, tray_w, CARD[1] + 34, 4, "e8dcff")
    s += label("Title", "Tray", 0, -22, 120, 16, "Your team", align=0)
    s += label("Help", "Tray", tray_w + 6, 0, 330, 64,
               "Drag an animal onto the schedule. Drop a placed card outside the grid to put it back.",
               align=0, valign=0, wrap=True)
    for i, (name, sp, c) in enumerate(EMPLOYEES):
        s += '[node name="Tray_%s" parent="Tray" instance=ExtResource("7_card")]\n' % name
        s += "position = Vector2(%d, 0)\n" % (i * TRAY_STEP)
        s += 'employee_name = "%s"\nspecies = "%s"\ncolor = %s\n' % (name, sp, col(c))
        s += "card_size = Vector2(%d, %d)\nis_tray = true\nremaining = 5\n\n" % CARD

    # container for the cards dragged out of the tray
    s += node2d("Cards", ".")
    return s


def build_card():
    ext = [
        ("1_script", "Script", "res://shift_card.gd"),
        ("2_frame", "Texture2D", "res://assets/textures/card_frame.png"),
    ]
    s = "[gd_scene load_steps=%d format=3]\n\n" % (len(ext) + 1)
    for i, t, p in ext:
        s += '[ext_resource type="%s" path="%s" id="%s"]\n' % (t, p, i)
    s += '\n[node name="ShiftCard" type="Node2D"]\nscript = ExtResource("1_script")\n\n'
    s += patch("Frame", ".", "2_frame", 0, 0, CARD[0], CARD[1], 3)
    s += '[node name="Portrait" type="ColorRect" parent="."]\n' + ctrl(1, 1, CARD[0] - 2, 24)
    s += "color = Color(1, 1, 1, 1)\n\n"
    s += '[node name="Sprite" type="Sprite2D" parent="."]\ncentered = false\nposition = Vector2(1, 2)\n\n'
    s += label("NameLabel", ".", 0, 0, 40, 16, "Name")
    s += label("CountLabel", ".", 0, CARD[1] - 17, CARD[0], 16, "x5")
    return s


if __name__ == "__main__":
    with open(os.path.join(ROOT, "main.tscn"), "w") as f:
        f.write(build_main())
    if "--card" in sys.argv:
        with open(os.path.join(ROOT, "shift_card.tscn"), "w") as f:
            f.write(build_card())
    print("scenes written")
