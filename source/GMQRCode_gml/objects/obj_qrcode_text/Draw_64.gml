qd_panel(40, 90, 620, 590, "Type a text (Ctrl+V pastes one)");
draw_set_colour(c_black);
draw_rectangle(56, 130, 644, 300, false);
qd_text(66, 138, qd_wrap(text, 62, 8) + ((current_time div 500) mod 2 == 0 ? "|" : ""));

qd_text(56, 320, "Error correction, at least");
var _level = qd_choice(56, 346, 138, ["Low 7%", "Medium 15%", "Quartile 25%", "High 30%"], options.level);
var _boost = qd_choice(56, 400, 284, ["Higher when it is free", "Exactly this level"], options.boost_level ? 0 : 1) == 0;
var _micro = qd_choice(56, 454, 284, ["QR code", "Micro QR when it fits"], options.micro);
if (_level != options.level || _boost != options.boost_level || _micro != options.micro)
{
    options.level = _level;
    options.boost_level = _boost;
    options.micro = _micro;
    make();
}
if (code != undefined)
{
    var _modes = ["digits", "capitals", "bytes", "kanji", "ECI"];
    var _parts = "";
    for (var _i = 0; _i < array_length(code.segments); _i++) _parts += (_i > 0 ? " + " : "") + string(code.segments[_i].count) + " " + _modes[code.segments[_i].mode];
    qd_text(56, 520, "Written as " + qd_wrap(_parts, 55, 3));
    qd_text(56, 640, "Made in " + string_format(made_in, 1, 2) + " ms", QD_COL_DIM);
}
qd_code(code, 690, 90, 550);
