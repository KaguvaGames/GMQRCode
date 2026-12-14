qd_panel(40, 90, 620, 440, "Style");
style.shape = qd_choice(56, 130, 186, ["Square", "Rounded", "Dot"], style.shape);
if (style.shape == QRCodeShape.Rounded) style.roundness = qd_slider("round", 70, 180, 250, "Roundness", style.roundness, 0, 1);
else style.module_scale = qd_slider("scale", 70, 180, 250, "Size of a module", style.module_scale, 0.4, 1);
style.finder_roundness = qd_slider("finder", 360, 180, 270, "Corner squares", style.finder_roundness, 0, 1);

var _names = [];
for (var _i = 0; _i < array_length(palettes); _i++) array_push(_names, palettes[_i][0]);
var _c = qd_choice(56, 250, 109, _names, colours);
if (_c != colours) { colours = _c; paint(); }

var _logo = qd_choice(56, 304, 186, ["No logo", "Logo"], style.logo == undefined ? 0 : 1);
style.logo = _logo == 0 ? undefined : spr_qrcode_logo;
if (_logo == 1) style.logo_scale = qd_slider("logo", 70, 360, 250, "Size of the logo", style.logo_scale, 0.1, 0.5);
if (_logo == 1 && qd_button(360, 364, 284, 34, "Largest that is safe")) style.logo_scale = qrcode_get_logo_scale(code, style);

qd_text(56, 430, "Error correction");
var _level = qd_choice(56, 456, 138, ["Low", "Medium", "Quartile", "High"], options.level);
if (_level != options.level) { options.level = _level; code = qrcode_create(text, options); }

// What would make it hard to scan
var _size = qrcode_get_fit_size(code, 550, style), _check = qrcode_check_style(code, style, _size), _lines = "";
for (var _i = 0; _i < array_length(_check.warnings); _i++) _lines += "- " + qd_wrap(_check.warnings[_i].text, 74, 3) + "\n";
qd_panel(40, 546, 620, 134, _check.ok ? "It will scan" : "");
if (!_check.ok) qd_text(56, 558, _lines, QD_COL_ERR, fa_left, 0.85);
else qd_text(56, 590, "Contrast " + string(round(_check.contrast * 100)) + "%. The logo uses " + string(round(_check.damage * 100)) + "% of what the code can repair.");
qd_code(code, 690, 90, 550, style);
