// The rooms' tabs
var _tabs = [["Text", rm_qrcode_text], ["Style", rm_qrcode_style], ["Content", rm_qrcode_content], ["Several codes", rm_qrcode_split]];
for (var _i = 0; _i < array_length(_tabs); _i++)
    if (qd_button(40 + _i * 170, 20, 160, 40, _tabs[_i][0], room == _tabs[_i][1]) && room != _tabs[_i][1]) room_goto(_tabs[_i][1]);
qd_text(1240, 30, autotest ? "AUTOTEST  pass " + string(global.at.pass) + "  fail " + string(global.at.fail) : qrcode_get_version(), QD_COL_DIM, fa_right);
