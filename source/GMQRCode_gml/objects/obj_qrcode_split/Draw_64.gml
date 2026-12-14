qd_panel(40, 90, 330, 590, "Several codes, one text");
qd_text(56, 130, qd_wrap(string(string_length(text)) + " characters in " + string(array_length(codes)) + " codes.\n\nScanner apps that know Structured Append put them back together in any order. Most phone cameras do not: they show one piece at a time.", 31, 9));
var _n = round(qd_slider("count", 70, 300, 270, "Codes", count, 2, 16));
if (_n != count)
{
    count = _n;
    codes = qrcode_create_split(text, options, count);
}
qd_text(56, 370, qd_wrap(qd_describe(codes[0]), 31, 4), QD_COL_DIM);

var _columns = ceil(sqrt(count * 1.5)), _rows = ceil(count / _columns), _room = floor(min(850 / _columns, 590 / _rows));
for (var _i = 0; _i < array_length(codes); _i++)
{
    var _size = qrcode_get_fit_size(codes[_i], _room - 12);
    qrcode_draw(codes[_i], 390 + (_i mod _columns) * _room + (_room - _size) div 2, 90 + (_i div _columns) * _room + (_room - _size) div 2, _size);
}
