// GMQRCode demo: a small immediate-mode UI (Draw GUI only).

#macro QD_COL_PANEL   make_colour_rgb(36, 40, 50)
#macro QD_COL_BTN     make_colour_rgb(52, 58, 72)
#macro QD_COL_BTN_HOT make_colour_rgb(70, 80, 100)
#macro QD_COL_ACCENT  make_colour_rgb(0, 190, 180)
#macro QD_COL_TEXT    make_colour_rgb(230, 232, 238)
#macro QD_COL_DIM     make_colour_rgb(140, 146, 160)
#macro QD_COL_ERR     make_colour_rgb(255, 110, 100)

function qd_text(_x, _y, _text, _col = QD_COL_TEXT, _halign = fa_left, _scale = 1)
{
    draw_set_halign(_halign);
    draw_set_valign(fa_top);
    draw_set_colour(_col);
    draw_text_transformed(_x, _y, _text, _scale, _scale, 0);
    draw_set_halign(fa_left);
}

/// Text cut into lines of at most _chars characters, and at most _lines of them
function qd_wrap(_text, _chars, _lines)
{
    var _out = "", _n = 0;
    _text = string_replace_all(_text, "\r", "");
    for (var _i = 1, _col = 0; _i <= string_length(_text); _i++)
    {
        var _c = string_char_at(_text, _i), _word = 0;
        // a word that does not fit goes to the next line, if it fits there
        if (_c == " ") for (_word = 1; _word <= _chars && _i + _word <= string_length(_text); _word++) if (string_pos(string_char_at(_text, _i + _word), " \n") > 0) break;
        if (_word > 0 && _word <= _chars && _col + _word > _chars) _c = "\n";
        if (_c == "\n" || _col >= _chars)
        {
            _n++;
            if (_n >= _lines) return _out + " ...";
            _out += "\n";
            _col = 0;
            if (_c == "\n") continue;
        }
        _out += _c;
        _col++;
    }
    return _out;
}

function qd_panel(_x, _y, _w, _h, _title = "")
{
    draw_set_colour(QD_COL_PANEL);
    draw_roundrect_ext(_x, _y, _x + _w, _y + _h, 12, 12, false);
    if (_title != "") qd_text(_x + 16, _y + 12, _title, QD_COL_ACCENT);
}

/// A button; true on the frame it is clicked. _on draws it highlighted
function qd_button(_x, _y, _w, _h, _label, _on = false)
{
    var _hot = point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), _x, _y, _x + _w, _y + _h);
    draw_set_colour(_on ? QD_COL_ACCENT : (_hot ? QD_COL_BTN_HOT : QD_COL_BTN));
    draw_roundrect_ext(_x, _y, _x + _w, _y + _h, 8, 8, false);
    qd_text(_x + _w / 2, _y + (_h - string_height("A")) / 2, _label, _on ? c_black : QD_COL_TEXT, fa_center);
    return _hot && mouse_check_button_pressed(mb_left);
}

/// A row of buttons, one of them on; returns the index of the chosen one
function qd_choice(_x, _y, _w, _labels, _current)
{
    for (var _i = 0; _i < array_length(_labels); _i++) if (qd_button(_x + _i * (_w + 8), _y, _w, 34, _labels[_i], _i == _current)) _current = _i;
    return _current;
}

/// A slider from _min to _max; returns the new value. _key tells the sliders of a room apart
function qd_slider(_key, _x, _y, _w, _label, _value, _min, _max)
{
    static _held = "";
    var _mx = device_mouse_x_to_gui(0), _my = device_mouse_y_to_gui(0), _bar = _y + 34;
    qd_text(_x, _y, _label);
    if (mouse_check_button_pressed(mb_left) && point_in_rectangle(_mx, _my, _x - 12, _bar - 14, _x + _w + 12, _bar + 14)) _held = _key;
    if (!mouse_check_button(mb_left)) _held = "";
    if (_held == _key) _value = lerp(_min, _max, clamp((_mx - _x) / _w, 0, 1));
    var _at = _x + _w * (_value - _min) / (_max - _min);
    draw_set_colour(QD_COL_BTN);
    draw_roundrect_ext(_x, _bar - 3, _x + _w, _bar + 3, 6, 6, false);
    draw_set_colour(QD_COL_ACCENT);
    draw_circle(_at, _bar, 10, false);
    return _value;
}

/// A code in the middle of a square, in whole pixels per module, and what it is under it
function qd_code(_code, _x, _y, _room, _style = undefined)
{
    if (_code == undefined) { qd_text(_x, _y + _room / 2, qd_wrap(qrcode_last_error(), 60, 6), QD_COL_ERR); return; }
    var _size = qrcode_get_fit_size(_code, _room, _style);
    qrcode_draw(_code, _x + floor((_room - _size) / 2), _y + floor((_room - _size) / 2), _size, _style);
    qd_text(_x + _room / 2, _y + _room + 8, qd_describe(_code), QD_COL_DIM, fa_center);
}

function qd_describe(_code)
{
    static _levels = ["no repair", "Low", "Medium", "Quartile", "High"];
    return (_code.micro ? "Micro QR M" : "Version ") + string(_code.version) + ", " + string(_code.size) + " x " + string(_code.size) + ", level " + _levels[_code.level + 1] + ", mask " + string(_code.mask)
        + ", " + string(_code.bits_used) + " of " + string(_code.bits_capacity) + " bits";
}
