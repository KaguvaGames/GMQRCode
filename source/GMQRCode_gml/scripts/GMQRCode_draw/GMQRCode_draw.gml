// GMQRCode_draw: draws the codes of GMQRCode, with colours, round or dotted modules and a logo, and says when a style makes them hard to
// scan. Needs the script GMQRCode and the shader shd_qrcode.
//
//   qrcode_draw(code, 40, 40, 320);                  // any Draw event; the size includes the quiet zone
//
//   style = new QRCodeStyle();                       // Create event
//   style.shape = QRCodeShape.Rounded;
//   style.dark = make_colour_rgb(20, 30, 90);
//   style.logo = spr_logo;
//   code = qrcode_create(link, options);             // options.level = QRCodeLevel.High: a logo hides part of the code
//   sprite = qrcode_create_sprite(code, 8, style);   // 8 pixels per module; delete it with sprite_delete
//
// A code is one quad and one shader, whatever its size, so drawing it every frame is cheap. Where shaders do not work, the code is drawn in
// plain squares with its colours and its logo.

#macro __QRCODE_SPRITES_KEPT 32

// How the modules look
enum QRCodeShape
{
    Square = 0,
    Rounded = 1,    // neighbours melt together, free corners are round (QRCodeStyle.roundness)
    Dot = 2         // each module is a dot (QRCodeStyle.module_scale)
}

// What qrcode_check_style can say
enum QRCodeWarning
{
    LowContrast = 1,    // the dark and light colours are too close
    Inverted = 2,       // light modules on a dark background: many readers do not see them
    Transparent = 3,    // no background: the game must put a light one behind the code
    SmallModules = 4,   // QRCodeStyle.module_scale is so small that the code fades
    QuietZone = 5,      // less empty border than the standard asks for
    LogoTooLarge = 6,   // the logo hides more than half of what error correction can repair
    LogoOverPatterns = 7, // the logo covers a finder pattern or the format information
    TooFewPixels = 8    // fewer than 3 pixels per module
}

/// @desc How a code looks. Change the fields you need; one style can serve many codes.
function QRCodeStyle() constructor
{
    dark = c_black;                         // colour of the modules
    light = c_white;                        // colour of the background and the quiet zone
    light_alpha = 1;                        // 0: no background
    dark_end = undefined;                   // a colour: the modules go from dark to this one
    gradient_angle = 315;                   // the way they go, in degrees: 0 right, 90 up, 315 down and to the right
    finder = undefined;                     // a colour for the three large corner squares
    shape = QRCodeShape.Square;             // a QRCodeShape
    roundness = 1;                          // Rounded: 0 square to 1 fully round
    module_scale = 1;                       // Square and Dot: width of a module, 0.5 to 1
    finder_roundness = 0;                   // the corner squares: 0 square to 1 circles. Some simple readers only find square ones
    quiet_zone = -1;                        // empty border in modules; -1 for what the standard asks (4, Micro QR 2)
    logo = undefined;                       // a sprite for the middle
    logo_image = 0;                         // its image
    logo_scale = 0.2;                       // its longest side, as a part of the code's side
    logo_margin = 0.5;                      // light room around it, in modules; it grows to whole modules

    __checked = undefined;
}

/// @desc What qrcode_check_style found.
function QRCodeCheck() constructor
{
    ok = true;          // no warnings
    warnings = [];      // an array of { kind (a QRCodeWarning), text }
    contrast = 1;       // between the dark and light colours, 0 to 1. Under 0.4 gives a warning
    damage = 0;         // what the logo hides, as a part of what error correction can repair. 1 or more: it can't be read
}

// ---------------------------------------------------------------------------------------------------------------------
// Drawing
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Draws a code, in any Draw event. It follows draw_set_alpha. Any size works; whole pixels per module (qrcode_get_fit_size) look
/// sharpest. The first time a code is drawn with a style that is hard to scan, the output window says why.
/// @param {Struct.QRCode} _code The code. undefined draws nothing
/// @param {Real} _x Left
/// @param {Real} _y Top
/// @param {Real} _size Width and height, quiet zone included
/// @param {Struct.QRCodeStyle} _style Leave it out for black squares on white
/// @returns {Bool} true when it was drawn
function qrcode_draw(_code, _x, _y, _size, _style = undefined)
{
    return __qrcode_draw(_code, _x, _y, _size, _style, 0);
}

/// @desc Draws a code on a new surface. Surfaces can be lost at any time: check surface_exists and make it again, or use a sprite.
/// @param {Struct.QRCode} _code The code
/// @param {Real} _module_size Pixels per module, a whole number. 8 is a good start
/// @param {Struct.QRCodeStyle} _style Leave it out for black squares on white
/// @returns {Id.Surface} The surface, or undefined (see qrcode_last_error). Free it with surface_free
function qrcode_create_surface(_code, _module_size = 8, _style = undefined)
{
    if (!qrcode_is_code(_code)) return __qrcode_fail(QRCodeError.InvalidArgument, "not a code");
    if (!is_numeric(_module_size) || _module_size < 1) return __qrcode_fail(QRCodeError.InvalidArgument, "module_size must be 1 or more");
    _module_size = floor(_module_size);
    var _side = qrcode_get_width(_code, _module_size, _style);
    if (_side > 16384) return __qrcode_fail(QRCodeError.InvalidArgument, "the picture would be " + string(_side) + " pixels wide: use a smaller module_size");
    var _surface = surface_create(_side, _side);
    if (!surface_exists(_surface)) return __qrcode_fail(QRCodeError.DrawFailed, "the surface could not be made");

    var _world = matrix_get(matrix_world), _alpha = draw_get_alpha();
    __qrcode_texture(_code); // before the target changes: it makes a surface too
    surface_set_target(_surface);
    matrix_set(matrix_world, matrix_build_identity());
    draw_set_alpha(1);
    draw_clear_alpha(_style == undefined ? c_white : _style.light, 0);
    gpu_push_state();
    gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha);
    var _ok = __qrcode_draw(_code, 0, 0, _side, _style, 1);
    gpu_pop_state();
    surface_reset_target();
    draw_set_alpha(_alpha);
    matrix_set(matrix_world, _world);
    if (!_ok) { surface_free(_surface); return undefined; }
    return _surface;
}

/// @desc Draws a code into a new sprite: the simplest way to show a code that does not change, or to save it (sprite_save).
/// @param {Struct.QRCode} _code The code
/// @param {Real} _module_size Pixels per module, a whole number. 8 is a good start
/// @param {Struct.QRCodeStyle} _style Leave it out for black squares on white
/// @param {Real} _xorigin Origin of the sprite
/// @param {Real} _yorigin Origin of the sprite
/// @returns {Asset.GMSprite} The sprite, or undefined (see qrcode_last_error). Delete it with sprite_delete
function qrcode_create_sprite(_code, _module_size = 8, _style = undefined, _xorigin = 0, _yorigin = 0)
{
    var _surface = qrcode_create_surface(_code, _module_size, _style);
    if (_surface == undefined) return undefined;
    var _side = surface_get_width(_surface), _sprite = sprite_create_from_surface(_surface, 0, 0, _side, _side, false, false, _xorigin, _yorigin);
    surface_free(_surface);
    if (!sprite_exists(_sprite)) return __qrcode_fail(QRCodeError.DrawFailed, "the sprite could not be made");
    return _sprite;
}

/// @desc The picture of a code as RGBA pixels in a new buffer, ready for buffer_set_surface or a PNG writer. It is made without the graphics
/// card, so it works on a server and outside Draw events, but only knows the colours and the quiet zone of a style: no shapes, gradient or logo.
/// @param {Struct.QRCode} _code The code
/// @param {Real} _module_size Pixels per module, a whole number
/// @param {Struct.QRCodeStyle} _style Leave it out for black on white
/// @returns {Id.Buffer} The buffer, with qrcode_get_width pixels per side and 4 bytes per pixel, or undefined (see qrcode_last_error). Delete it
/// with buffer_delete
function qrcode_create_buffer(_code, _module_size = 1, _style = undefined)
{
    if (!qrcode_is_code(_code)) return __qrcode_fail(QRCodeError.InvalidArgument, "not a code");
    if (!is_numeric(_module_size) || _module_size < 1) return __qrcode_fail(QRCodeError.InvalidArgument, "module_size must be 1 or more");
    _module_size = floor(_module_size);
    if (_style == undefined) _style = __qrcode_style_default();
    var _side = qrcode_get_width(_code, _module_size, _style), _q = __qrcode_quiet(_code, _style), _n = _code.size, _m = _code.__modules, _line = _side * 4;
    var _b = buffer_create(_side * _line, buffer_fixed, 1), _pixels = buffer_create(_line, buffer_fixed, 1); // all, and one line of them
    var _dark = colour_get_red(_style.dark) + colour_get_green(_style.dark) * 256 + colour_get_blue(_style.dark) * 65536 + 255 * 16777216;
    var _light = colour_get_red(_style.light) + colour_get_green(_style.light) * 256 + colour_get_blue(_style.light) * 65536 + round(clamp(_style.light_alpha, 0, 1) * 255) * 16777216;
    var _finder = _style.finder == undefined ? _dark : colour_get_red(_style.finder) + colour_get_green(_style.finder) * 256 + colour_get_blue(_style.finder) * 65536 + 255 * 16777216;
    for (var _y = 0; _y < _n + _q * 2; _y++)
    {
        var _start = _y * _module_size * _line, _row = _y - _q;
        buffer_seek(_pixels, buffer_seek_start, 0);
        for (var _x = -_q; _x < _n + _q; _x++)
        {
            var _colour = _light;
            if (_x >= 0 && _row >= 0 && _x < _n && _row < _n && _m[_row * _n + _x] == 1)
                _colour = ((_x < 7 && _row < 7) || (!_code.micro && ((_x >= _n - 7 && _row < 7) || (_x < 7 && _row >= _n - 7)))) ? _finder : _dark;
            repeat (_module_size) buffer_write(_pixels, buffer_u32, _colour);
        }
        for (var _i = 0; _i < _module_size; _i++) buffer_copy(_pixels, 0, _line, _b, _start + _i * _line);
    }
    buffer_delete(_pixels);
    buffer_seek(_b, buffer_seek_start, 0);
    return _b;
}

/// @desc Width and height of a picture of the code in pixels, quiet zone included.
/// @param {Struct.QRCode} _code The code
/// @param {Real} _module_size Pixels per module
/// @param {Struct.QRCodeStyle} _style Leave it out for the standard quiet zone
/// @returns {Real}
function qrcode_get_width(_code, _module_size, _style = undefined)
{
    return (_code.size + __qrcode_quiet(_code, _style) * 2) * _module_size;
}

/// @desc The largest size up to _room with whole pixels per module, for qrcode_draw. Returns _room itself when a module would get less than one pixel.
/// @param {Struct.QRCode} _code The code
/// @param {Real} _room Pixels there are
/// @param {Struct.QRCodeStyle} _style Leave it out for the standard quiet zone
/// @returns {Real}
function qrcode_get_fit_size(_code, _room, _style = undefined)
{
    var _modules = qrcode_get_width(_code, 1, _style);
    return _room < _modules ? _room : floor(_room / _modules) * _modules;
}

/// @desc Frees the small sprites kept for the codes drawn lately. The next qrcode_draw makes its own again. Only needed to get the last bit of memory back.
function qrcode_draw_flush()
{
    var _list = __qrcode_draw_state().sprites;
    for (var _i = 0; _i < array_length(_list); _i++) if (sprite_exists(_list[_i].sprite)) sprite_delete(_list[_i].sprite);
    __qrcode_draw_state().sprites = [];
}

// ---------------------------------------------------------------------------------------------------------------------
// Will it scan?
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Looks for what makes a style hard to scan. The colours are compared by brightness, as readers do. For the logo it counts, block by block,
/// the codewords it hides against the ones error correction can repair, so it is exact for this code.
/// @param {Struct.QRCode} _code The code
/// @param {Struct.QRCodeStyle} _style The style
/// @param {Real} _size The size it is drawn at, in screen pixels, to check that too; 0 skips it
/// @returns {Struct.QRCodeCheck} What it found, or undefined (see qrcode_last_error)
function qrcode_check_style(_code, _style, _size = 0)
{
    if (!qrcode_is_code(_code)) return __qrcode_fail(QRCodeError.InvalidArgument, "not a code");
    if (!is_struct(_style) || !is_instanceof(_style, QRCodeStyle)) return __qrcode_fail(QRCodeError.InvalidArgument, "style must be a QRCodeStyle struct");
    var _check = new QRCodeCheck();
    var _warn = function(_check, _kind, _text)
    {
        _check.ok = false;
        array_push(_check.warnings, { kind: _kind, text: _text });
    };

    // Colours: the worst of the ones in use
    var _light = __qrcode_brightness(_style.light), _contrast = _light - __qrcode_brightness(_style.dark);
    if (_style.dark_end != undefined) _contrast = min(_contrast, _light - __qrcode_brightness(_style.dark_end));
    if (_style.finder != undefined) _contrast = min(_contrast, _light - __qrcode_brightness(_style.finder));
    _check.contrast = max(_contrast, 0);
    if (_contrast < 0) _warn(_check, QRCodeWarning.Inverted, "the modules are lighter than the background: many readers do not see such codes");
    else if (_contrast < 0.4) _warn(_check, QRCodeWarning.LowContrast, "the contrast is " + string(round(_contrast * 100)) + "%: make the modules darker or the background lighter until it is over 40%");
    if (_style.light_alpha < 1) _warn(_check, QRCodeWarning.Transparent, "the background is transparent: what is behind the code must be light and even");

    // Modules and border
    if (_style.shape != QRCodeShape.Rounded && _style.module_scale < 0.6) _warn(_check, QRCodeWarning.SmallModules, "module_scale " + string(_style.module_scale) + " leaves too little of each module: 0.6 or more reads well");
    var _quiet = __qrcode_quiet(_code, _style);
    if (_quiet < qrcode_get_quiet_zone(_code)) _warn(_check, QRCodeWarning.QuietZone, "the quiet zone is " + string(_quiet) + " modules, the standard asks for " + string(qrcode_get_quiet_zone(_code)));
    if (_size > 0 && _size / (_code.size + _quiet * 2) < 3) _warn(_check, QRCodeWarning.TooFewPixels, "a module is only " + string(_size / (_code.size + _quiet * 2)) + " pixels: draw it larger, shorten the text or lower the level");

    // Logo
    var _hole = __qrcode_hole(_code, _style);
    if (_hole != undefined)
    {
        _check.damage = __qrcode_damage(_code, _hole);
        if (_check.damage >= 1) _warn(_check, QRCodeWarning.LogoTooLarge, "the logo hides more than the code can repair: it can't be read. Use QRCodeLevel.High or a smaller logo_scale");
        else if (_check.damage > 0.5) _warn(_check, QRCodeWarning.LogoTooLarge, "the logo uses " + string(round(_check.damage * 100)) + "% of what the code can repair, which leaves little for dirt and glare. Stay under 50%: QRCodeLevel.High or a smaller logo_scale");
        if (_hole.left < 9 && _hole.top < 9) _warn(_check, QRCodeWarning.LogoOverPatterns, "the logo covers the corner patterns: readers can't find the code");
    }
    return _check;
}

/// @desc The largest logo_scale that keeps enough error correction free.
/// @param {Struct.QRCode} _code The code
/// @param {Struct.QRCodeStyle} _style The style, with its logo and logo_margin set. It is not changed
/// @param {Real} _damage How much of the error correction the logo may use, 0 to 1
/// @returns {Real} The scale, 0 when not even a small logo fits
function qrcode_get_logo_scale(_code, _style, _damage = 0.5)
{
    var _old = _style.logo_scale, _best = 0;
    for (var _s = 0.04; _s <= 0.6; _s += 0.01)
    {
        _style.logo_scale = _s;
        var _hole = __qrcode_hole(_code, _style);
        if (_hole == undefined || (_hole.left < 9 && _hole.top < 9) || __qrcode_damage(_code, _hole) > _damage) break;
        _best = _s;
    }
    _style.logo_scale = _old;
    return _best;
}

// ---------------------------------------------------------------------------------------------------------------------
// Internal
// ---------------------------------------------------------------------------------------------------------------------

function __qrcode_draw_state()
{
    static _s = { sprites: [], uniforms: undefined, no_shader: false };
    return _s;
}

function __qrcode_style_default()
{
    static _style = new QRCodeStyle();
    return _style;
}

function __qrcode_quiet(_code, _style)
{
    return (_style == undefined || _style.quiet_zone < 0) ? qrcode_get_quiet_zone(_code) : floor(_style.quiet_zone);
}

/// Brightness of a colour, 0 to 1, with the weights readers use
function __qrcode_brightness(_colour)
{
    return (colour_get_red(_colour) * 0.299 + colour_get_green(_colour) * 0.587 + colour_get_blue(_colour) * 0.114) / 255;
}

/// The modules as a sprite of one pixel each, from its top left corner: white and solid where dark, nothing where light. Its side is a power
/// of two, because HTML5 gives wrong texture coordinates for a sprite made from any other surface. The ones of the last codes drawn are kept
function __qrcode_texture(_code)
{
    var _list = __qrcode_draw_state().sprites, _count = array_length(_list), _entry;
    for (var _i = _count - 1; _i >= 0; _i--)
        if (_list[_i].code == _code)
        {
            _entry = _list[_i];
            if (!sprite_exists(_entry.sprite)) { array_delete(_list, _i, 1); break; }
            if (_i != _count - 1) { array_delete(_list, _i, 1); array_push(_list, _entry); }
            return _entry.sprite;
        }
    if (array_length(_list) >= __QRCODE_SPRITES_KEPT) { sprite_delete(_list[0].sprite); array_delete(_list, 0, 1); }

    var _n = _code.size, _m = _code.__modules, _side = 16;
    while (_side < _n) _side *= 2;
    var _b = buffer_create(_side * _side * 4, buffer_fixed, 1);
    buffer_fill(_b, 0, buffer_u32, 0, _side * _side * 4);
    for (var _y = 0; _y < _n; _y++)
    {
        buffer_seek(_b, buffer_seek_start, _y * _side * 4);
        for (var _x = 0; _x < _n; _x++) buffer_write(_b, buffer_u32, _m[_y * _n + _x] == 1 ? 0xFFFFFFFF : 0);
    }
    var _surface = surface_create(_side, _side), _sprite = -1;
    if (surface_exists(_surface))
    {
        buffer_set_surface(_b, _surface, 0);
        _sprite = sprite_create_from_surface(_surface, 0, 0, _side, _side, false, false, 0, 0);
        surface_free(_surface);
    }
    buffer_delete(_b);
    if (!sprite_exists(_sprite)) return __qrcode_fail(QRCodeError.DrawFailed, "the texture of the code could not be made");
    array_push(_list, { code: _code, sprite: _sprite });
    return _sprite;
}

/// The room for the logo: { left, top, right, bottom } in modules, and { x, y, w, h } of the logo itself. undefined without a logo
function __qrcode_hole(_code, _style)
{
    if (_style.logo == undefined || !sprite_exists(_style.logo) || _style.logo_scale <= 0) return undefined;
    var _n = _code.size, _aspect = sprite_get_height(_style.logo) / max(sprite_get_width(_style.logo), 1);
    var _w = _style.logo_scale * _n, _h = _w;
    if (_aspect > 1) _w = _h / _aspect; else _h = _w * _aspect;
    var _left = clamp(floor(_n / 2 - _w / 2 - _style.logo_margin + 0.05), 0, _n div 2), _top = clamp(floor(_n / 2 - _h / 2 - _style.logo_margin + 0.05), 0, _n div 2);
    return { left: _left, top: _top, right: _n - _left, bottom: _n - _top, x: (_n - _w) / 2, y: (_n - _h) / 2, w: _w, h: _h };
}

/// The most codewords one block loses under the hole, as a part of those it can repair
function __qrcode_damage(_code, _hole)
{
    var _geo = __qrcode_geometry(_code.version, _code.micro), _b = __qrcode_blocks(_code.version, _code.micro, _code.level), _order = _geo.order, _n = _geo.size;
    var _blocks = _b.blocks, _short = _b.short_data, _data = _short * _blocks + _blocks - _b.shorts, _lost = array_create(_blocks, 0), _last = -1;
    var _half = (_code.micro && _code.version mod 2 == 1) ? _data * 8 - 4 : __QRCODE_INF; // M1 and M3: the last data codeword has 4 bits
    var _all = _code.micro ? array_length(_order) : (_data + _b.ecc * _blocks) * 8;
    for (var _i = 0; _i < _all; _i++)
    {
        var _x = _order[_i] mod _n, _y = _order[_i] div _n;
        if (_x < _hole.left || _x >= _hole.right || _y < _hole.top || _y >= _hole.bottom) continue;
        var _word = (_i >= _half ? _i + 4 : _i) div 8;
        if (_word == _last) continue;
        _last = _word;
        if (_word >= _data) _lost[(_word - _data) mod _blocks]++;
        else if (_word < _short * _blocks) _lost[_word mod _blocks]++;
        else _lost[_b.shorts + _word - _short * _blocks]++;
    }
    var _most = 0;
    for (var _i = 0; _i < _blocks; _i++) _most = max(_most, _lost[_i]);
    if (_most == 0) return 0;

    // Codewords a block can repair: half of those of error correction, and a little less in the smallest codes (ISO/IEC 18004, table 9)
    var _repair = _b.ecc div 2;
    if (_code.micro) _repair = [[], [0], [1, 2], [2, 3], [3, 5, 7]][_code.version][max(_code.level, 0)];
    else if (_code.version == 1 && _code.level == QRCodeLevel.Low) _repair = 2;
    else if ((_code.version == 1 && _code.level == QRCodeLevel.Medium) || (_code.version == 2 && _code.level == QRCodeLevel.Low)) _repair = 4;
    return _repair == 0 ? _most : _most / (_repair + (_most > _repair ? 0 : 0.001));
}

/// Screen pixels per unit of the coordinates being drawn in, for the smooth edges. 1 when it can't be known (3D)
function __qrcode_pixel_scale()
{
    var _m = matrix_multiply(matrix_multiply(matrix_get(matrix_world), matrix_get(matrix_view)), matrix_get(matrix_projection));
    if (abs(_m[3]) + abs(_m[7]) + abs(_m[11]) > 0.0001) return 1; // a perspective
    var _target = surface_get_target(), _w, _h;
    if (_target != -1 && surface_exists(_target)) { _w = surface_get_width(_target); _h = surface_get_height(_target); }
    else { _w = window_get_width(); _h = window_get_height(); }
    if (view_enabled && _target == application_surface) { _w = view_wport[view_current]; _h = view_hport[view_current]; }
    var _s = point_distance(0, 0, _m[0] * _w / 2, _m[1] * _h / 2);
    return (_s > 0.02 && _s < 100) ? _s : 1;
}

/// A filled box. draw_rectangle leaves out the last row and column on some platforms and not on others
function __qrcode_box(_x, _y, _w, _h, _colour, _alpha)
{
    draw_primitive_begin(pr_trianglestrip);
    draw_vertex_colour(_x, _y, _colour, _alpha);
    draw_vertex_colour(_x + _w, _y, _colour, _alpha);
    draw_vertex_colour(_x, _y + _h, _colour, _alpha);
    draw_vertex_colour(_x + _w, _y + _h, _colour, _alpha);
    draw_primitive_end();
}

/// _pixel_scale: screen pixels per unit, 0 to work it out
function __qrcode_draw(_code, _x, _y, _size, _style, _pixel_scale)
{
    if (!qrcode_is_code(_code)) { __qrcode_fail(QRCodeError.InvalidArgument, "not a code"); return false; }
    if (_style == undefined) _style = __qrcode_style_default();
    else if (_style.__checked != _code)
    {
        _style.__checked = _code;
        var _check = qrcode_check_style(_code, _style);
        if (_check != undefined)
            for (var _i = 0; _i < array_length(_check.warnings); _i++) show_debug_message("[GMQRCode] This code may not scan: " + _check.warnings[_i].text);
    }
    var _sprite = __qrcode_texture(_code);
    if (_sprite == undefined) return false;
    var _state = __qrcode_draw_state(), _n = _code.size, _q = __qrcode_quiet(_code, _style), _module = _size / (_n + _q * 2), _alpha = draw_get_alpha();
    var _hole = __qrcode_hole(_code, _style), _filter = gpu_get_texfilter();

    if (!_state.no_shader && shaders_are_supported() && shader_is_compiled(shd_qrcode))
    {
        if (_state.uniforms == undefined)
            _state.uniforms = { uv: shader_get_uniform(shd_qrcode, "u_uv"), grid: shader_get_uniform(shd_qrcode, "u_grid"), shape: shader_get_uniform(shd_qrcode, "u_shape"), dark: shader_get_uniform(shd_qrcode, "u_dark"),
                dark_end: shader_get_uniform(shd_qrcode, "u_dark_end"), direction: shader_get_uniform(shd_qrcode, "u_direction"), light: shader_get_uniform(shd_qrcode, "u_light"), finder: shader_get_uniform(shd_qrcode, "u_finder"), hole: shader_get_uniform(shd_qrcode, "u_hole") };
        if (_pixel_scale <= 0) _pixel_scale = __qrcode_pixel_scale();
        var _u = _state.uniforms, _uv = sprite_get_uvs(_sprite, 0), _before = shader_current(), _end = _style.dark_end == undefined ? _style.dark : _style.dark_end, _finder = _style.finder == undefined ? _style.dark : _style.finder;
        // the gradient runs from edge to edge of the code, whatever its angle
        var _dx = dcos(_style.gradient_angle), _dy = -dsin(_style.gradient_angle), _long = abs(_dx) + abs(_dy);
        shader_set(shd_qrcode);
        shader_set_uniform_f(_u.uv, _uv[0], _uv[1], 1 / (_uv[2] - _uv[0]), 1 / (_uv[3] - _uv[1]));
        shader_set_uniform_f(_u.grid, _n, _q, 1 / max(_module * _pixel_scale, 0.001), _code.micro ? 1 : 0);
        shader_set_uniform_f(_u.shape, _style.shape, clamp(_style.module_scale, 0.1, 1), clamp(_style.roundness, 0, 1) * 0.5, clamp(_style.finder_roundness, 0, 1) * 3.5);
        shader_set_uniform_f(_u.dark, colour_get_red(_style.dark) / 255, colour_get_green(_style.dark) / 255, colour_get_blue(_style.dark) / 255, _style.dark_end == undefined ? 0 : 1);
        shader_set_uniform_f(_u.dark_end, colour_get_red(_end) / 255, colour_get_green(_end) / 255, colour_get_blue(_end) / 255, 1);
        shader_set_uniform_f(_u.direction, _dx / _long, _dy / _long, 1 / sprite_get_width(_sprite));
        shader_set_uniform_f(_u.light, colour_get_red(_style.light) / 255, colour_get_green(_style.light) / 255, colour_get_blue(_style.light) / 255, clamp(_style.light_alpha, 0, 1));
        shader_set_uniform_f(_u.finder, colour_get_red(_finder) / 255, colour_get_green(_finder) / 255, colour_get_blue(_finder) / 255, _style.finder == undefined ? 0 : 1);
        if (_hole == undefined) shader_set_uniform_f(_u.hole, -9, -9, -9, -9);
        else shader_set_uniform_f(_u.hole, _hole.left, _hole.top, _hole.right, _hole.bottom);
        gpu_set_texfilter(false);
        draw_sprite_stretched_ext(_sprite, 0, _x, _y, _size, _size, c_white, _alpha);
        gpu_set_texfilter(_filter);
        if (_before == -1) shader_reset(); else shader_set(_before);
    }
    else
    {
        // Plain squares
        __qrcode_box(_x, _y, _size, _size, _style.light, _alpha * clamp(_style.light_alpha, 0, 1));
        gpu_set_texfilter(false);
        draw_sprite_part_ext(_sprite, 0, 0, 0, _n, _n, _x + _q * _module, _y + _q * _module, _module, _module, _style.dark, _alpha);
        gpu_set_texfilter(_filter);
        if (_hole != undefined) __qrcode_box(_x + (_q + _hole.left) * _module, _y + (_q + _hole.top) * _module, (_hole.right - _hole.left) * _module, (_hole.bottom - _hole.top) * _module, _style.light, _alpha);
    }
    if (_hole != undefined) draw_sprite_stretched_ext(_style.logo, _style.logo_image, _x + (_q + _hole.x) * _module, _y + (_q + _hole.y) * _module, _hole.w * _module, _hole.h * _module, c_white, _alpha);
    return true;
}
