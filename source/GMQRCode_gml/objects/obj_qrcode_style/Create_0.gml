/// Shapes, colours and a logo, with the warnings about what would not scan
text = "https://play.example/join?room=K7QX";
options = new QRCodeOptions();
options.level = QRCodeLevel.High;
code = qrcode_create(text, options);
style = new QRCodeStyle();
style.shape = QRCodeShape.Rounded;
style.finder_roundness = 0.5;
style.logo = spr_qrcode_logo;
colours = 1;

// name, modules, end of the gradient, corner squares, background
palettes = [
    ["Black", c_black, undefined, undefined, c_white],
    ["Night", make_colour_rgb(20, 30, 90), make_colour_rgb(150, 20, 110), undefined, c_white],
    ["Forest", make_colour_rgb(10, 80, 50), undefined, make_colour_rgb(150, 60, 0), make_colour_rgb(255, 250, 230)],
    ["Pale", make_colour_rgb(150, 190, 220), undefined, undefined, c_white],
    ["Inverted", c_white, undefined, undefined, make_colour_rgb(20, 24, 40)]
];
paint = function()
{
    var _p = palettes[colours];
    style.dark = _p[1];
    style.dark_end = _p[2];
    style.finder = _p[3];
    style.light = _p[4];
};
paint();
