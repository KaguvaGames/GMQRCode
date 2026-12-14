// GMQRCode: create QR codes and Micro QR codes inside a game.
//
// Pure GML: no native library, so it runs on every platform GameMaker exports to. This script is the encoder and needs
// nothing else. GMQRCode_draw draws the codes (sprites, surfaces, colours, shapes, a logo), GMQRCode_text writes the texts
// for links, Wi-Fi, contacts and events, and GMQRCode_kanji lets Japanese text take less room.
//
//   code = qrcode_create("https://example.com/join?room=K7QX");   // Create event
//   qrcode_draw(code, 40, 40, 320);                               // Draw event, GMQRCode_draw
//
// Rules every function follows:
// - A function that makes something returns undefined when it can't; qrcode_last_error() says why, in words, and
//   qrcode_last_error_code() as a QRCodeError.
// - Text is encoded as UTF-8, like every phone expects.
// - Numbers handed to the game are plain reals. In HTML5 the bit operators give 64-bit integers, and one of those times a
//   fraction is truncated, so what leaves the library goes through real() or arithmetic.
// Names starting with __ are internal.

#macro GMQRCODE_VERSION "0.1.0"
#macro __QRCODE_INF 1000000000
#macro __QRCODE_ALNUM_CHARS "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:"

// Error correction: how much of the code can be dirty, torn or covered and still be read
enum QRCodeLevel
{
    None = -1,      // only the smallest Micro QR code (M1): mistakes are noticed, not repaired
    Low = 0,        // about 7% of the code
    Medium = 1,     // about 15%
    Quartile = 2,   // about 25%
    High = 3        // about 30%: for logos and codes that get dirty
}

// How a stretch of data is written. qrcode_create picks the best mix by itself
enum QRCodeMode
{
    Numeric = 0,        // 0-9, 3.3 bits each
    Alphanumeric = 1,   // 0-9 A-Z space $ % * + - . / :, 5.5 bits each
    Bytes = 2,          // anything, 8 bits per byte
    Kanji = 3,          // Japanese characters of Shift JIS, 13 bits each instead of 24. Needs GMQRCode_kanji
    Eci = 4             // not data: names the text encoding of what follows
}

// Micro QR codes are smaller (11 to 17 modules) and hold up to 35 digits or 15 bytes. Most phone cameras do not read them
enum QRCodeMicro
{
    Never = 0,
    Prefer = 1,     // a Micro QR code when the data fits, a normal one when not
    Only = 2
}

enum QRCodeError
{
    Ok = 0,
    InvalidArgument = -1,   // a value out of range, or not a code / text / buffer
    TooLong = -2,           // the data does not fit the largest version allowed
    Unsupported = -3,       // this mode or option does not exist in the kind of code asked for
    TooManyCodes = -4,      // qrcode_create_split would need more than 16 codes
    DrawFailed = -5         // no surface or sprite could be made
}

// ---------------------------------------------------------------------------------------------------------------------
// Structs
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Options of qrcode_create and its relatives. Change the fields you need.
function QRCodeOptions() constructor
{
    level = QRCodeLevel.Medium;     // the least error correction you accept
    boost_level = true;             // use a higher level when it costs no extra size
    version_min = 1;                // 1 (21x21 modules) to 40 (177x177). The smallest version that fits is used
    version_max = 40;               // fewer modules are easier to scan: limit it when the code is drawn small
    mask = -1;                      // 0 to 7 (Micro QR: 0 to 3) forces a mask pattern; -1 picks the best
    micro = QRCodeMicro.Never;      // a QRCodeMicro value
    eci = false;                    // true: state that the text is UTF-8. Correct, but some old readers show garbage
    kanji = true;                   // use Kanji mode where it saves room (needs the script GMQRCode_kanji)
}

/// @desc A finished code, made by the qrcode_create functions. Read its fields, don't change them.
function QRCode(_geometry, _level, _mask) constructor
{
    version = _geometry.version;    // 1 to 40, or 1 to 4 for a Micro QR code (M1 to M4)
    micro = _geometry.micro;        // true for a Micro QR code
    size = _geometry.size;          // modules per side, without the quiet zone
    level = _level;                 // the QRCodeLevel it got, which may be higher than the one asked for
    mask = _mask;                   // the mask pattern used
    bits_used = 0;                  // bits of data, out of bits_capacity
    bits_capacity = 0;              // what this version and level can hold
    segments = [];                  // how the data was written: an array of { mode, count }
    sequence_index = 0;             // codes of qrcode_create_split: this one's place, from 0
    sequence_count = 1;             // and how many there are

    __modules = undefined;          // size * size values, row by row: 1 dark, 0 light
}

// ---------------------------------------------------------------------------------------------------------------------
// Creating codes
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Encodes a text in the smallest code it fits in.
/// @param {String} _text The text: a link, or one made by the qrcode_text_* functions
/// @param {Struct.QRCodeOptions} _options Leave it out for the defaults
/// @returns {Struct.QRCode} The code, or undefined (see qrcode_last_error)
function qrcode_create(_text, _options = undefined)
{
    var _o = __qrcode_options(_options);
    if (_o == undefined) return undefined;
    var _items = __qrcode_items_from_text(_text, _o.kanji);
    if (_items == undefined) return undefined;
    return __qrcode_fit(_items, _o);
}

/// @desc Encodes the bytes of a buffer. Readers show bytes that are not UTF-8 text in different ways; a game that reads the
/// code itself gets them back exactly.
/// @param {Id.Buffer} _buffer Any buffer; it is only read
/// @param {Real} _offset First byte
/// @param {Real} _count How many bytes (up to 2953), or -1 for the rest of the buffer
/// @param {Struct.QRCodeOptions} _options Leave it out for the defaults
/// @returns {Struct.QRCode} The code, or undefined (see qrcode_last_error)
function qrcode_create_bytes(_buffer, _offset = 0, _count = -1, _options = undefined)
{
    var _o = __qrcode_options(_options);
    if (_o == undefined) return undefined;
    var _items = __qrcode_items_from_buffer(_buffer, _offset, _count);
    if (_items == undefined) return undefined;
    return __qrcode_fit(_items, _o);
}

/// @desc Encodes segments you chose yourself, in order. Only needed to control the modes: qrcode_create already finds the best mix.
/// @param {Array<Struct>} _segments Made with qrcode_segment, qrcode_segment_bytes and qrcode_segment_eci
/// @param {Struct.QRCodeOptions} _options Leave it out for the defaults
/// @returns {Struct.QRCode} The code, or undefined (see qrcode_last_error)
function qrcode_create_segments(_segments, _options = undefined)
{
    var _o = __qrcode_options(_options);
    if (_o == undefined) return undefined;
    if (!is_array(_segments)) return __qrcode_fail(QRCodeError.InvalidArgument, "segments is not an array");
    for (var _i = 0; _i < array_length(_segments); _i++)
        if (!is_struct(_segments[_i])) return __qrcode_fail(QRCodeError.InvalidArgument, "segment " + string(_i) + " is not a segment");
    return __qrcode_fit(undefined, _o, _segments);
}

/// @desc Splits a long text over several codes (Structured Append, up to 16). Scanner apps and libraries that know it put the text
/// back together in any order; the cameras of most phones do not, and show one piece at a time. A text that fits one code gives one
/// normal code.
/// @param {String} _text The text
/// @param {Struct.QRCodeOptions} _options version_max sets how large each code may be. Leave it out for the defaults
/// @param {Real} _codes How many codes to make (2 to 16), or 0 for as few as possible
/// @returns {Array<Struct.QRCode>} The codes, all of the same size, or undefined (see qrcode_last_error)
function qrcode_create_split(_text, _options = undefined, _codes = 0)
{
    var _o = __qrcode_options(_options);
    if (_o == undefined) return undefined;
    var _items = __qrcode_items_from_text(_text, _o.kanji);
    if (_items == undefined) return undefined;
    return __qrcode_split(_items, _o, _codes);
}

/// @desc qrcode_create_split for the bytes of a buffer.
/// @param {Id.Buffer} _buffer Any buffer; it is only read
/// @param {Real} _offset First byte
/// @param {Real} _count How many bytes, or -1 for the rest of the buffer
/// @param {Struct.QRCodeOptions} _options version_max sets how large each code may be. Leave it out for the defaults
/// @param {Real} _codes How many codes to make (2 to 16), or 0 for as few as possible
/// @returns {Array<Struct.QRCode>} The codes, or undefined (see qrcode_last_error)
function qrcode_create_split_bytes(_buffer, _offset = 0, _count = -1, _options = undefined, _codes = 0)
{
    var _o = __qrcode_options(_options);
    if (_o == undefined) return undefined;
    var _items = __qrcode_items_from_buffer(_buffer, _offset, _count);
    if (_items == undefined) return undefined;
    return __qrcode_split(_items, _o, _codes);
}

// ---------------------------------------------------------------------------------------------------------------------
// Segments
// ---------------------------------------------------------------------------------------------------------------------

/// @desc A stretch of text in one mode, for qrcode_create_segments.
/// @param {Enum.QRCodeMode} _mode Numeric, Alphanumeric, Bytes (as UTF-8) or Kanji
/// @param {String} _text The text: every character must exist in that mode
/// @returns {Struct} The segment, or undefined (see qrcode_last_error)
function qrcode_segment(_mode, _text)
{
    if (!is_numeric(_mode) || _mode < QRCodeMode.Numeric || _mode > QRCodeMode.Kanji) return __qrcode_fail(QRCodeError.InvalidArgument, "mode must be Numeric, Alphanumeric, Bytes or Kanji");
    if (_mode == QRCodeMode.Kanji && !variable_global_exists("__qrcode_kanji_rows")) return __qrcode_fail(QRCodeError.Unsupported, "Kanji mode needs the script GMQRCode_kanji");
    var _it = __qrcode_items_from_text(_text, _mode == QRCodeMode.Kanji);
    if (_it == undefined) return undefined;
    if (_mode != QRCodeMode.Bytes)
    {
        var _of = _mode == QRCodeMode.Numeric ? _it.digit : (_mode == QRCodeMode.Kanji ? _it.kanji : _it.alnum);
        for (var _i = 0; _i < _it.count; _i++)
            if (_of[_i] < 0) return __qrcode_fail(QRCodeError.InvalidArgument, "character " + string(_i + 1) + " of the text does not exist in this mode");
    }
    return __qrcode_segment_make(_it, 0, _it.count, _mode);
}

/// @desc A stretch of raw bytes, for qrcode_create_segments.
/// @param {Id.Buffer} _buffer Any buffer; it is only read
/// @param {Real} _offset First byte
/// @param {Real} _count How many bytes, or -1 for the rest of the buffer
/// @returns {Struct} The segment, or undefined (see qrcode_last_error)
function qrcode_segment_bytes(_buffer, _offset = 0, _count = -1)
{
    var _it = __qrcode_items_from_buffer(_buffer, _offset, _count);
    return _it == undefined ? undefined : __qrcode_segment_make(_it, 0, _it.count, QRCodeMode.Bytes);
}

/// @desc States the text encoding of the segments after it (an Extended Channel Interpretation), for qrcode_create_segments.
/// @param {Real} _number The ECI number: 26 is UTF-8, 20 Shift JIS, 3 ISO 8859-1
/// @returns {Struct} The segment, or undefined (see qrcode_last_error)
function qrcode_segment_eci(_number = 26)
{
    if (!is_numeric(_number) || _number < 0 || _number >= 1000000) return __qrcode_fail(QRCodeError.InvalidArgument, "an ECI number goes from 0 to 999999");
    return { mode: QRCodeMode.Eci, count: 0, data: floor(_number) };
}

// ---------------------------------------------------------------------------------------------------------------------
// Reading codes and errors
// ---------------------------------------------------------------------------------------------------------------------

/// @desc Whether a module (one small square of the code) is dark. Outside the code everything is light.
/// @param {Struct.QRCode} _code The code
/// @param {Real} _x Column, from 0 at the left
/// @param {Real} _y Row, from 0 at the top
/// @returns {Bool} true when dark
function qrcode_get_module(_code, _x, _y)
{
    var _n = _code.size;
    if (_x < 0 || _y < 0 || _x >= _n || _y >= _n) return false;
    return _code.__modules[_y * _n + _x] == 1;
}

/// @desc The modules as a new buffer of size * size bytes, row by row: 1 dark, 0 light. Delete it with buffer_delete.
/// @param {Struct.QRCode} _code The code
/// @returns {Id.Buffer} The buffer, or undefined when the first argument is not a code
function qrcode_create_module_buffer(_code)
{
    if (!qrcode_is_code(_code)) return __qrcode_fail(QRCodeError.InvalidArgument, "not a code");
    var _m = _code.__modules, _count = array_length(_m);
    var _b = buffer_create(_count, buffer_fixed, 1);
    for (var _i = 0; _i < _count; _i++) buffer_write(_b, buffer_u8, _m[_i]);
    buffer_seek(_b, buffer_seek_start, 0);
    return _b;
}

/// @desc The code drawn with text characters, for the console of a game server or a log. Use two characters per module, so that it comes
/// out square.
/// @param {Struct.QRCode} _code The code
/// @param {String} _dark A dark module. The defaults suit dark text on a light background: swap the two on a dark console
/// @param {String} _light A light module
/// @returns {String} Lines ending in a line break, with the quiet zone around the code
function qrcode_to_text(_code, _dark = "##", _light = "  ")
{
    if (!qrcode_is_code(_code)) { __qrcode_fail(QRCodeError.InvalidArgument, "not a code"); return ""; }
    var _n = _code.size, _q = qrcode_get_quiet_zone(_code), _m = _code.__modules;
    var _b = buffer_create(1024, buffer_grow, 1);
    for (var _y = -_q; _y < _n + _q; _y++)
    {
        for (var _x = -_q; _x < _n + _q; _x++)
            buffer_write(_b, buffer_text, (_x >= 0 && _y >= 0 && _x < _n && _y < _n && _m[_y * _n + _x] == 1) ? _dark : _light);
        buffer_write(_b, buffer_text, "\n");
    }
    buffer_write(_b, buffer_u8, 0);
    buffer_seek(_b, buffer_seek_start, 0);
    var _s = buffer_read(_b, buffer_string);
    buffer_delete(_b);
    return _s;
}

/// @desc The empty border a code needs, in modules: 4, or 2 for a Micro QR code.
/// @param {Struct.QRCode} _code The code
/// @returns {Real}
function qrcode_get_quiet_zone(_code)
{
    return _code.micro ? 2 : 4;
}

/// @desc How many characters fit in a version, in one mode (how many bytes, for Bytes).
/// @param {Real} _version 1 to 40, or 1 to 4 for Micro QR
/// @param {Enum.QRCodeLevel} _level The error correction level
/// @param {Enum.QRCodeMode} _mode Numeric, Alphanumeric, Bytes or Kanji
/// @param {Bool} _micro true for Micro QR
/// @returns {Real} The number of characters, 0 when that combination does not exist
function qrcode_get_capacity(_version, _level, _mode, _micro = false)
{
    if (_mode < 0 || _mode > 3 || _version < 1 || _version > (_micro ? 4 : 40) || _level < -1 || _level > 3) return 0;
    var _bits = __qrcode_capacity_bits(_version, _level, _micro), _w = __qrcode_count_bits(_version, _mode, _micro);
    if (_bits == 0 || _w < 0) return 0;
    _bits -= (_micro ? _version - 1 : 4) + _w;
    var _left;
    switch (_mode)
    {
        case QRCodeMode.Numeric: _left = _bits mod 10; return (_bits div 10) * 3 + (_left >= 7 ? 2 : (_left >= 4 ? 1 : 0));
        case QRCodeMode.Alphanumeric: return (_bits div 11) * 2 + ((_bits mod 11) >= 6 ? 1 : 0);
        case QRCodeMode.Bytes: return _bits div 8;
    }
    return _bits div 13;
}

/// @desc Whether a value is a code made by this library.
/// @param {Any} _code Anything
/// @returns {Bool}
function qrcode_is_code(_code)
{
    return is_struct(_code) && is_instanceof(_code, QRCode) && is_array(_code.__modules);
}

/// @desc Why the last call that failed did, in words. Empty when none has.
/// @returns {String}
function qrcode_last_error() { return __qrcode_state().error_text; }

/// @desc Why the last call that failed did, as a QRCodeError. A call that works does not clear it.
/// @returns {Enum.QRCodeError}
function qrcode_last_error_code() { return __qrcode_state().error_code; }

/// @desc The library's version.
/// @returns {String}
function qrcode_get_version() { return "GMQRCode " + GMQRCODE_VERSION; }

// ---------------------------------------------------------------------------------------------------------------------
// Internal: tables
// ---------------------------------------------------------------------------------------------------------------------

function __qrcode_state()
{
    static _s = undefined;
    if (_s != undefined) return _s;
    _s = {
        error_code: QRCodeError.Ok,
        error_text: "",
        // [level][version]: error correction codewords per block, and blocks (ISO/IEC 18004, table 9)
        ecc: [
            [0, 7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28, 28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
            [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28],
            [0, 13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30, 28, 30, 30, 30, 30, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
            [0, 17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28, 30, 24, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30]],
        blocks: [
            [0, 1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8, 8, 9, 9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25],
            [0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49],
            [0, 1, 1, 2, 2, 4, 4, 6, 6, 8, 8, 8, 10, 12, 16, 12, 17, 16, 18, 21, 20, 23, 23, 25, 27, 29, 34, 34, 35, 38, 40, 43, 45, 48, 51, 53, 56, 59, 62, 65, 68],
            [0, 1, 1, 2, 4, 4, 4, 5, 6, 8, 8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25, 25, 34, 30, 32, 35, 37, 40, 42, 45, 48, 51, 54, 57, 60, 63, 66, 70, 74, 77, 81]],
        // Micro QR [version][level]: data bits, error correction codewords, and the number in the format information. M1 has no level: it is in
        // the first column
        micro_bits: [[], [20, 0, 0, 0], [40, 32, 0, 0], [84, 68, 0, 0], [128, 112, 80, 0]],
        micro_ecc: [[], [2, 0, 0, 0], [5, 6, 0, 0], [6, 8, 0, 0], [8, 10, 14, 0]],
        micro_symbol: [[], [0, 0, 0, 0], [1, 2, 0, 0], [3, 4, 0, 0], [5, 6, 7, 0]],
        exp: array_create(512, 0),
        log: array_create(256, 0),
        generators: array_create(31, undefined),
        products: array_create(31, undefined),
        // true: rows of modules and codewords of error correction are worked on as whole numbers, 40 or 50 at a time, which is several times
        // faster in GameMaker's VM and in YYC. In JavaScript, where 64-bit numbers are emulated, going one by one is faster. Same result
        wide: os_browser == browser_not_a_browser,
        ones: array_create(1024, 0),
        byte_bits: array_create(256, undefined),
        mask_rows: undefined,
        alnum: array_create(128, -1),
        masks: array_create(8, undefined),
        micro_masks: undefined,
        kanji: undefined,
        geometry: [],
        geometry_cells: 0
    };

    // The field GF(256) of the Reed-Solomon code
    var _x = 1;
    for (var _i = 0; _i < 255; _i++)
    {
        _s.exp[_i] = _x;
        _s.exp[_i + 255] = _x;
        _s.log[_x] = _i;
        _x *= 2;
        if (_x > 255) _x = real(_x ^ 0x11D);
    }
    for (var _i = 1; _i < 1024; _i++) _s.ones[_i] = _s.ones[_i div 2] + _i mod 2;
    for (var _i = 0; _i < 256; _i++) _s.byte_bits[_i] = [_i div 128, (_i div 64) mod 2, (_i div 32) mod 2, (_i div 16) mod 2, (_i div 8) mod 2, (_i div 4) mod 2, (_i div 2) mod 2, _i mod 2];
    for (var _i = 0; _i < 45; _i++) _s.alnum[ord(string_char_at(__QRCODE_ALNUM_CHARS, _i + 1))] = _i;

    // Every mask pattern repeats after 12 rows and 12 columns. 1 turns the module over
    for (var _m = 0; _m < 8; _m++)
    {
        var _t = array_create(144, 0);
        for (var _r = 0; _r < 12; _r++)
            for (var _c = 0; _c < 12; _c++)
            {
                var _v = 0;
                switch (_m)
                {
                    case 0: _v = (_r + _c) mod 2; break;
                    case 1: _v = _r mod 2; break;
                    case 2: _v = _c mod 3; break;
                    case 3: _v = (_r + _c) mod 3; break;
                    case 4: _v = (_r div 2 + _c div 3) mod 2; break;
                    case 5: _v = (_r * _c) mod 2 + (_r * _c) mod 3; break;
                    case 6: _v = ((_r * _c) mod 2 + (_r * _c) mod 3) mod 2; break;
                    case 7: _v = ((_r + _c) mod 2 + (_r * _c) mod 3) mod 2; break;
                }
                _t[_r * 12 + _c] = _v == 0 ? 1 : 0;
            }
        _s.masks[_m] = _t;
    }
    _s.micro_masks = [_s.masks[1], _s.masks[4], _s.masks[6], _s.masks[7]];
    return _s;
}

function __qrcode_fail(_code, _text)
{
    var _s = __qrcode_state();
    _s.error_code = _code;
    _s.error_text = _text;
    return undefined;
}

/// Checks the options; returns them (the defaults when there are none) or undefined
function __qrcode_options(_o)
{
    static _defaults = new QRCodeOptions();
    if (_o == undefined) return _defaults;
    if (!is_struct(_o) || !is_instanceof(_o, QRCodeOptions)) return __qrcode_fail(QRCodeError.InvalidArgument, "options must be a QRCodeOptions struct");
    if (!is_numeric(_o.level) || _o.level < QRCodeLevel.None || _o.level > QRCodeLevel.High) return __qrcode_fail(QRCodeError.InvalidArgument, "options.level must be a QRCodeLevel");
    if (!is_numeric(_o.version_min) || !is_numeric(_o.version_max) || _o.version_min < 1 || _o.version_max > 40 || _o.version_min > _o.version_max)
        return __qrcode_fail(QRCodeError.InvalidArgument, "options.version_min and version_max must be between 1 and 40, in order");
    if (!is_numeric(_o.mask) || _o.mask < -1 || _o.mask > (_o.micro == QRCodeMicro.Never ? 7 : 3)) return __qrcode_fail(QRCodeError.InvalidArgument, "options.mask must be -1, or 0 to 7 (0 to 3 with Micro QR)");
    return _o;
}

/// Data bits of a version, 0 when it has no such level
function __qrcode_capacity_bits(_version, _level, _micro)
{
    var _s = __qrcode_state();
    if (_micro)
    {
        if (_version == 1) return _level == QRCodeLevel.None ? 20 : 0;
        return _level < 0 ? 0 : _s.micro_bits[_version][_level];
    }
    _level = max(_level, 0);
    return (__qrcode_raw_bits(_version) div 8 - _s.ecc[_level][_version] * _s.blocks[_level][_version]) * 8;
}

/// Modules left for data and error correction
function __qrcode_raw_bits(_version)
{
    var _r = (16 * _version + 128) * _version + 64;
    if (_version >= 2)
    {
        var _a = _version div 7 + 2;
        _r -= (25 * _a - 10) * _a - 55;
        if (_version >= 7) _r -= 36;
    }
    return _r;
}

/// Width of a segment's character count, -1 when the version has no such mode
function __qrcode_count_bits(_version, _mode, _micro)
{
    static _widths = [[10, 12, 14], [9, 11, 13], [8, 16, 16], [8, 10, 12]];
    if (_mode == QRCodeMode.Eci) return _micro ? -1 : 0;
    if (_micro)
    {
        switch (_mode)
        {
            case QRCodeMode.Numeric: return _version + 2;
            case QRCodeMode.Alphanumeric: return _version >= 2 ? _version + 1 : -1;
            case QRCodeMode.Bytes: return _version >= 3 ? _version + 1 : -1;
        }
        return _version >= 3 ? _version : -1;
    }
    return _widths[_mode][_version <= 9 ? 0 : (_version <= 26 ? 1 : 2)];
}

// ---------------------------------------------------------------------------------------------------------------------
// Internal: from text to segments
// ---------------------------------------------------------------------------------------------------------------------

/// The bytes of a text in UTF-8. HTML5 writes an emoji as two halves of three bytes (surrogates), which no reader understands: they are
/// joined here into the four bytes it should have
function __qrcode_utf8(_text)
{
    var _b = buffer_create(string_length(_text) * 2 + 16, buffer_grow, 1), _out = [], _n = 0;
    buffer_write(_b, buffer_text, _text);
    var _size = buffer_tell(_b);
    buffer_seek(_b, buffer_seek_start, 0);
    repeat (_size)
    {
        _out[_n++] = buffer_read(_b, buffer_u8);
        if (_n >= 6 && _out[_n - 3] == 0xED && _out[_n - 2] >= 0xB0 && _out[_n - 6] == 0xED && _out[_n - 5] >= 0xA0 && _out[_n - 5] < 0xB0)
        {
            var _cp = 65536 + ((_out[_n - 5] - 160) * 64 + _out[_n - 4] - 128) * 1024 + (_out[_n - 2] - 176) * 64 + _out[_n - 1] - 128;
            _n -= 2;
            _out[_n - 4] = 240 + _cp div 262144;
            _out[_n - 3] = 128 + (_cp div 4096) mod 64;
            _out[_n - 2] = 128 + (_cp div 64) mod 64;
            _out[_n - 1] = 128 + _cp mod 64;
        }
    }
    buffer_delete(_b);
    array_resize(_out, _n);
    return _out;
}

/// The characters of a text, with the value of each one in every mode (-1: it does not exist there)
function __qrcode_items_from_text(_text, _use_kanji)
{
    if (!is_string(_text)) return __qrcode_fail(QRCodeError.InvalidArgument, "the text is not a string");
    var _bytes = __qrcode_utf8(_text), _size = array_length(_bytes);

    var _alnum_of = __qrcode_state().alnum, _kanji_of = undefined;
    var _digit = [], _alnum = [], _kanji = [], _off = [], _n = 0, _ascii = true, _all_kanji = _use_kanji;
    for (var _i = 0; _i < _size;)
    {
        var _c = _bytes[_i], _len = 1;
        _off[_n] = _i;
        if (_c < 128)
        {
            _digit[_n] = (_c >= 48 && _c <= 57) ? _c - 48 : -1;
            _alnum[_n] = _alnum_of[_c];
            _kanji[_n] = -1;
        }
        else
        {
            _ascii = false;
            _len = _c >= 240 ? 4 : (_c >= 224 ? 3 : 2);
            if (_i + _len > _size) _len = _size - _i;
            var _k = -1;
            if (_all_kanji && (_len == 2 || _len == 3))
            {
                if (_kanji_of == undefined) _kanji_of = __qrcode_kanji_table();
                var _cp = _len == 3 ? (_c - 224) * 4096 + (_bytes[_i + 1] - 128) * 64 + _bytes[_i + 2] - 128 : (_c - 192) * 64 + _bytes[_i + 1] - 128;
                if (is_array(_kanji_of) && _cp >= 0 && _cp < 65536) _k = _kanji_of[_cp];
            }
            _digit[_n] = -1;
            _alnum[_n] = -1;
            _kanji[_n] = _k;
            if (_k < 0) _all_kanji = false;
        }
        _i += _len;
        _n++;
    }
    _off[_n] = _size;
    // All or nothing: with Shift JIS and UTF-8 in one code, readers have to guess which is which
    if (!_ascii && !_all_kanji) _kanji = array_create(_n, -1);
    return { count: _n, digit: _digit, alnum: _alnum, kanji: _kanji, off: _off, bytes: _bytes, ascii: _ascii };
}

function __qrcode_items_from_buffer(_buffer, _offset, _count)
{
    if (is_undefined(_buffer) || is_string(_buffer) || is_struct(_buffer) || is_array(_buffer) || !buffer_exists(_buffer)) return __qrcode_fail(QRCodeError.InvalidArgument, "the buffer does not exist");
    var _size = buffer_get_size(_buffer);
    if (_count < 0) _count = _size - _offset;
    if (_offset < 0 || _count < 0 || _offset + _count > _size) return __qrcode_fail(QRCodeError.InvalidArgument, "offset and count go past the end of the buffer");
    var _bytes = array_create(_count, 0), _off = array_create(_count + 1, _count), _none = array_create(_count, -1), _tell = buffer_tell(_buffer);
    buffer_seek(_buffer, buffer_seek_start, _offset);
    for (var _i = 0; _i < _count; _i++) { _bytes[_i] = buffer_read(_buffer, buffer_u8); _off[_i] = _i; }
    buffer_seek(_buffer, buffer_seek_start, _tell);
    return { count: _count, digit: _none, alnum: _none, kanji: _none, off: _off, bytes: _bytes, ascii: true };
}

/// Unicode -> 13-bit value of Kanji mode, or false when the script GMQRCode_kanji is not in the project
function __qrcode_kanji_table()
{
    var _s = __qrcode_state();
    if (_s.kanji != undefined) return _s.kanji;
    if (!variable_global_exists("__qrcode_kanji_rows")) { _s.kanji = false; return false; }
    // Each row: the value of its first character, then the characters in the order of their values ("!" fills the empty places)
    var _t = array_create(65536, -1), _rows = global.__qrcode_kanji_rows;
    for (var _r = 0; _r < array_length(_rows); _r++)
    {
        var _b = buffer_create(1024, buffer_grow, 1);
        buffer_write(_b, buffer_text, _rows[_r][1]);
        var _size = buffer_tell(_b), _value = _rows[_r][0];
        buffer_seek(_b, buffer_seek_start, 0);
        while (_size > 0)
        {
            var _c = buffer_read(_b, buffer_u8), _d, _e;
            _size--;
            if (_c >= 224)
            {
                _d = buffer_read(_b, buffer_u8);
                _e = buffer_read(_b, buffer_u8);
                _size -= 2;
                _t[(_c - 224) * 4096 + (_d - 128) * 64 + _e - 128] = _value;
            }
            else if (_c >= 192)
            {
                _d = buffer_read(_b, buffer_u8);
                _size--;
                _t[(_c - 192) * 64 + _d - 128] = _value;
            }
            _value++;
        }
        buffer_delete(_b);
    }
    _s.kanji = _t;
    return _t;
}

/// { mode, count, data }: data has the digits, character values, bytes or 13-bit values, one number each
function __qrcode_segment_make(_it, _from, _to, _mode)
{
    var _data = [], _src = _it.bytes, _a = _from, _b = _to;
    switch (_mode)
    {
        case QRCodeMode.Numeric: _src = _it.digit; break;
        case QRCodeMode.Alphanumeric: _src = _it.alnum; break;
        case QRCodeMode.Kanji: _src = _it.kanji; break;
        case QRCodeMode.Bytes: _a = _it.off[_from]; _b = _it.off[_to]; break;
    }
    if (_b > _a) array_copy(_data, 0, _src, _a, _b - _a);
    return { mode: _mode, count: _b - _a, data: _data };
}

/// Splits the items from _from on into the segments that take the fewest bits, for the header widths of one version, and stops where
/// _capacity (bits) is full. Dynamic programming over the four modes, in sixths of a bit so that 3 1/3 and 5 1/2 are whole numbers.
/// Returns { last, bits, segments }; segments stays undefined unless _build
function __qrcode_segment_best(_it, _from, _version, _micro, _capacity, _build)
{
    static _divisor = [1, 4, 16, 64];
    var _digit = _it.digit, _alnum = _it.alnum, _kanji = _it.kanji, _off = _it.off, _n = _it.count, _path = [];
    var _mode_bits = _micro ? _version - 1 : 4;
    var _hn = __qrcode_count_bits(_version, QRCodeMode.Numeric, _micro), _ha = __qrcode_count_bits(_version, QRCodeMode.Alphanumeric, _micro);
    var _hb = __qrcode_count_bits(_version, QRCodeMode.Bytes, _micro), _hk = __qrcode_count_bits(_version, QRCodeMode.Kanji, _micro);
    _hn = _hn < 0 ? __QRCODE_INF : (_hn + _mode_bits) * 6;
    _ha = _ha < 0 ? __QRCODE_INF : (_ha + _mode_bits) * 6;
    _hb = _hb < 0 ? __QRCODE_INF : (_hb + _mode_bits) * 6;
    _hk = _hk < 0 ? __QRCODE_INF : (_hk + _mode_bits) * 6;
    // What everything so far costs with a segment of each mode open at the end, its header included
    var _cn = _hn, _ca = _ha, _cb = _hb, _ck = _hk, _limit = _capacity * 6, _bits = 0, _last = _from, _end_mode = 2;
    for (var _i = _from; _i < _n; _i++)
    {
        _cn = _digit[_i] >= 0 ? _cn + 20 : __QRCODE_INF;
        _ca = _alnum[_i] >= 0 ? _ca + 33 : __QRCODE_INF;
        _ck = _kanji[_i] >= 0 ? _ck + 78 : __QRCODE_INF;
        _cb += (_off[_i + 1] - _off[_i]) * 48;
        // the cheapest way to end a segment here, in whole bits
        var _best = _cb, _mode = 2;
        if (_ca < _best) { _best = _ca; _mode = 1; }
        if (_cn < _best) { _best = _cn; _mode = 0; }
        if (_ck < _best) { _best = _ck; _mode = 3; }
        _best = ceil(_best / 6) * 6;
        if (_best > _limit || _best >= __QRCODE_INF) break;
        _bits = _best / 6;
        _last = _i + 1;
        _end_mode = _mode;
        // and to open the next one
        var _pn = 0, _pa = 1, _pb = 2, _pk = 3;
        if (_best + _hn < _cn) { _cn = _best + _hn; _pn = _mode; }
        if (_best + _ha < _ca) { _ca = _best + _ha; _pa = _mode; }
        if (_best + _hb < _cb) { _cb = _best + _hb; _pb = _mode; }
        if (_best + _hk < _ck) { _ck = _best + _hk; _pk = _mode; }
        if (_build) _path[_i - _from] = _pn + _pa * 4 + _pb * 16 + _pk * 64;
    }
    var _out = { last: _last, bits: _bits, segments: undefined };
    if (!_build) return _out;

    // Walk back: the mode of each character, equal neighbours together
    var _segments = [], _to = _last, _current = _end_mode;
    for (var _i = _last - 1; _i > _from; _i--)
    {
        var _before = (_path[_i - 1 - _from] div _divisor[_current]) mod 4;
        if (_before != _current)
        {
            array_push(_segments, __qrcode_segment_make(_it, _i, _to, _current));
            _to = _i;
            _current = _before;
        }
    }
    if (_to > _from) array_push(_segments, __qrcode_segment_make(_it, _from, _to, _current));
    _out.segments = array_reverse(_segments);
    return _out;
}

/// Bits of a list of segments in a version, or -1 when one can't be in it
function __qrcode_segments_bits(_segments, _version, _micro)
{
    var _bits = 0;
    for (var _i = 0; _i < array_length(_segments); _i++)
    {
        var _g = _segments[_i], _w = __qrcode_count_bits(_version, _g.mode, _micro), _n = _g.count;
        if (_w < 0 || (_g.mode != QRCodeMode.Eci && _n >= power(2, _w))) return -1;
        _bits += (_micro ? _version - 1 : 4) + _w;
        switch (_g.mode)
        {
            case QRCodeMode.Numeric: _bits += (_n div 3) * 10 + (_n mod 3 == 0 ? 0 : (_n mod 3) * 3 + 1); break;
            case QRCodeMode.Alphanumeric: _bits += (_n div 2) * 11 + (_n mod 2) * 6; break;
            case QRCodeMode.Bytes: _bits += _n * 8; break;
            case QRCodeMode.Kanji: _bits += _n * 13; break;
            case QRCodeMode.Eci: _bits += _g.data < 128 ? 8 : (_g.data < 16384 ? 16 : 24); break;
        }
    }
    return _bits;
}

// ---------------------------------------------------------------------------------------------------------------------
// Internal: choosing the version
// ---------------------------------------------------------------------------------------------------------------------

/// The smallest code for items, or for ready segments
function __qrcode_fit(_items, _o, _segments = undefined)
{
    var _eci = _o.eci && _items != undefined && !_items.ascii, _segs, _bits, _cap;
    if (_o.micro != QRCodeMicro.Never && !_eci)
        for (var _v = 1; _v <= 4; _v++)
        {
            _cap = __qrcode_capacity_bits(_v, _o.level, true);
            if (_cap == 0) continue;
            _segs = _segments;
            if (_items != undefined)
            {
                var _r = __qrcode_segment_best(_items, 0, _v, true, _cap, true);
                if (_r.last < _items.count) continue;
                _segs = _r.segments;
            }
            _bits = __qrcode_segments_bits(_segs, _v, true);
            if (_bits < 0 || _bits > _cap) continue;
            return __qrcode_build(_segs, _bits, _v, true, __qrcode_boost(_o, _bits, _v, true), _o.mask, undefined);
        }
    if (_o.micro == QRCodeMicro.Only)
        return _eci ? __qrcode_fail(QRCodeError.Unsupported, "Micro QR codes have no ECI") : __qrcode_fail(QRCodeError.TooLong, "the data does not fit a Micro QR code at this level");

    var _class = -1;
    _bits = -1;
    for (var _v = _o.version_min; _v <= _o.version_max; _v++)
    {
        // The best segments depend on the widths of the headers, which change at versions 10 and 27
        var _c = _v <= 9 ? 0 : (_v <= 26 ? 1 : 2);
        if (_c != _class)
        {
            _class = _c;
            _segs = _segments;
            if (_items != undefined)
            {
                _segs = __qrcode_segment_best(_items, 0, _v, false, __QRCODE_INF, true).segments;
                if (_eci) array_insert(_segs, 0, qrcode_segment_eci(26));
            }
            _bits = __qrcode_segments_bits(_segs, _v, false);
        }
        _cap = __qrcode_capacity_bits(_v, _o.level, false);
        if (_bits >= 0 && _bits <= _cap) return __qrcode_build(_segs, _bits, _v, false, __qrcode_boost(_o, _bits, _v, false), _o.mask, undefined);
    }
    return __qrcode_fail(QRCodeError.TooLong, "the data does not fit version " + string(_o.version_max) + " at this level (" + (_bits < 0 ? "one segment is too long" : string(_bits) + " bits, room for " + string(_cap))
        + "): shorten it, raise version_max, lower the level or use qrcode_create_split");
}

/// The highest level the data still fits in
function __qrcode_boost(_o, _bits, _version, _micro)
{
    var _level = _micro ? _o.level : max(_o.level, 0);
    if (_o.boost_level && _level >= 0)
        for (var _l = _level + 1; _l <= 3; _l++)
            if (_bits <= __qrcode_capacity_bits(_version, _l, _micro)) _level = _l;
    return _level;
}

/// Structured Append
function __qrcode_split(_items, _o, _codes)
{
    if (!is_numeric(_codes) || _codes < 0 || _codes > 16) return __qrcode_fail(QRCodeError.InvalidArgument, "the number of codes goes from 2 to 16, or 0 for as few as possible");
    if (_o.micro == QRCodeMicro.Only) return __qrcode_fail(QRCodeError.Unsupported, "Micro QR codes can't be joined");
    if (_codes <= 1)
    {
        var _one = __qrcode_fit(_items, _o);
        if (_one != undefined) return [_one];
        if (_codes == 1 || __qrcode_state().error_code != QRCodeError.TooLong) return undefined;
    }
    if (_codes > _items.count) return __qrcode_fail(QRCodeError.InvalidArgument, "the text has fewer characters than codes");

    // The smallest version that manages with that many codes, each one filled up
    var _head = 20 + ((_o.eci && !_items.ascii) ? 12 : 0);
    var _want = _codes >= 2 ? _codes : __qrcode_split_count(_items, _o, _o.version_max, _head);
    if (_want > 16 || (_codes >= 2 && __qrcode_split_count(_items, _o, _o.version_max, _head) > _want))
        return __qrcode_fail(_codes >= 2 ? QRCodeError.TooLong : QRCodeError.TooManyCodes, "the data does not fit " + string(min(_want, 16)) + " codes of version " + string(_o.version_max) + " at this level");
    var _version = _o.version_min, _high = _o.version_max;
    while (_version < _high)
    {
        var _mid = (_version + _high) div 2;
        if (__qrcode_split_count(_items, _o, _mid, _head) <= _want) _high = _mid; else _version = _mid + 1;
    }

    // Cut evenly when that fits; otherwise fill one after another
    var _cap = __qrcode_capacity_bits(_version, _o.level, false) - _head, _pieces = [], _even = true, _r;
    for (var _i = 0; _i < _want && _even; _i++)
    {
        var _piece = __qrcode_items_slice(_items, (_items.count * _i) div _want, (_items.count * (_i + 1)) div _want);
        _r = __qrcode_segment_best(_piece, 0, _version, false, _cap, true);
        _even = _r.last == _piece.count;
        array_push(_pieces, _r);
    }
    if (!_even)
    {
        _pieces = [];
        for (var _at = 0; _at < _items.count; _at = _r.last)
        {
            _r = __qrcode_segment_best(_items, _at, _version, false, _cap, true);
            array_push(_pieces, _r);
        }
        if (_codes >= 2 && array_length(_pieces) != _codes) return __qrcode_fail(QRCodeError.InvalidArgument, "the text can't be cut into exactly " + string(_codes) + " codes of one size; " + string(array_length(_pieces)) + " are enough");
    }

    // Every code gets the same level, and the same parity byte: all the bytes of the message XORed
    var _parity = 0, _most = 0, _out = [], _count = array_length(_pieces);
    for (var _i = 0; _i < _count; _i++)
    {
        _most = max(_most, _pieces[_i].bits + _head);
        for (var _s = 0; _s < array_length(_pieces[_i].segments); _s++) _parity = __qrcode_parity(_parity, _pieces[_i].segments[_s]);
    }
    var _level = __qrcode_boost(_o, _most, _version, false);
    for (var _i = 0; _i < _count; _i++)
    {
        var _segs = _pieces[_i].segments;
        if (_head > 20) array_insert(_segs, 0, qrcode_segment_eci(26));
        array_push(_out, __qrcode_build(_segs, _pieces[_i].bits + _head, _version, false, _level, _o.mask, { index: _i, count: _count, parity: _parity }));
    }
    return _out;
}

/// How many codes of a version the items fill (over 16: too many)
function __qrcode_split_count(_items, _o, _version, _head)
{
    var _cap = __qrcode_capacity_bits(_version, _o.level, false) - _head, _at = 0, _n = 0;
    while (_at < _items.count && _n <= 16)
    {
        var _last = __qrcode_segment_best(_items, _at, _version, false, _cap, false).last;
        if (_last <= _at) return 99;
        _at = _last;
        _n++;
    }
    return _n;
}

function __qrcode_items_slice(_it, _from, _to)
{
    var _n = _to - _from, _d = [], _a = [], _k = [], _o = [];
    array_copy(_d, 0, _it.digit, _from, _n);
    array_copy(_a, 0, _it.alnum, _from, _n);
    array_copy(_k, 0, _it.kanji, _from, _n);
    array_copy(_o, 0, _it.off, _from, _n + 1);
    return { count: _n, digit: _d, alnum: _a, kanji: _k, off: _o, bytes: _it.bytes, ascii: _it.ascii };
}

/// XORs the bytes of the message a segment stands for (in Kanji mode its Shift JIS bytes) into _parity
function __qrcode_parity(_parity, _segment)
{
    var _d = _segment.data;
    for (var _i = 0; _i < _segment.count; _i++)
    {
        var _v = _d[_i];
        switch (_segment.mode)
        {
            case QRCodeMode.Numeric: _v += 48; break;
            case QRCodeMode.Alphanumeric: _v = ord(string_char_at(__QRCODE_ALNUM_CHARS, _v + 1)); break;
            case QRCodeMode.Kanji:
                var _hi = _v div 192 + 0x81;
                if (_hi > 0x9F) _hi += 0x40;
                _v = _hi ^ (_v mod 192 + 0x40);
                break;
        }
        _parity = real(_parity ^ _v);
    }
    return _parity;
}

// ---------------------------------------------------------------------------------------------------------------------
// Internal: from segments to modules
// ---------------------------------------------------------------------------------------------------------------------

/// Appends the _count low bits of _value, highest first, to an array of 0 and 1
function __qrcode_put(_bits, _value, _count)
{
    var _at = array_length(_bits);
    for (var _i = _at + _count - 1; _i >= _at; _i--)
    {
        _bits[@ _i] = _value mod 2;
        _value = _value div 2;
    }
}

function __qrcode_build(_segments, _used, _version, _micro, _level, _mask, _sequence)
{
    static _mode_code = [1, 2, 4, 8, 7];
    var _state = __qrcode_state(), _byte_bits = _state.byte_bits;

    // 1. The data as bits
    var _bits = [], _capacity = __qrcode_capacity_bits(_version, _level, _micro), _mode_bits = _micro ? _version - 1 : 4, _summary = [];
    if (_sequence != undefined)
    {
        __qrcode_put(_bits, 3, 4);
        __qrcode_put(_bits, _sequence.index, 4);
        __qrcode_put(_bits, _sequence.count - 1, 4);
        __qrcode_put(_bits, _sequence.parity, 8);
    }
    for (var _s = 0; _s < array_length(_segments); _s++)
    {
        var _g = _segments[_s], _d = _g.data, _n = _g.count, _i = 0;
        array_push(_summary, { mode: _g.mode, count: _n });
        __qrcode_put(_bits, _micro ? _g.mode : _mode_code[_g.mode], _mode_bits);
        __qrcode_put(_bits, _n, __qrcode_count_bits(_version, _g.mode, _micro));
        switch (_g.mode)
        {
            case QRCodeMode.Numeric:
                for (_i = 0; _i + 2 < _n; _i += 3) __qrcode_put(_bits, _d[_i] * 100 + _d[_i + 1] * 10 + _d[_i + 2], 10);
                if (_n mod 3 == 2) __qrcode_put(_bits, _d[_n - 2] * 10 + _d[_n - 1], 7);
                if (_n mod 3 == 1) __qrcode_put(_bits, _d[_n - 1], 4);
                break;
            case QRCodeMode.Alphanumeric:
                for (_i = 0; _i + 1 < _n; _i += 2) __qrcode_put(_bits, _d[_i] * 45 + _d[_i + 1], 11);
                if (_n mod 2 == 1) __qrcode_put(_bits, _d[_n - 1], 6);
                break;
            case QRCodeMode.Bytes:
                var _at = array_length(_bits);
                for (_i = 0; _i < _n; _i++) { array_copy(_bits, _at, _byte_bits[_d[_i]], 0, 8); _at += 8; }
                break;
            case QRCodeMode.Kanji: for (_i = 0; _i < _n; _i++) __qrcode_put(_bits, _d[_i], 13); break;
            case QRCodeMode.Eci:
                if (_d < 128) __qrcode_put(_bits, _d, 8);
                else if (_d < 16384) __qrcode_put(_bits, 0x8000 + _d, 16);
                else __qrcode_put(_bits, 0xC00000 + _d, 24);
                break;
        }
    }

    // 2. Terminator and padding. M1 and M3 end in half a codeword
    __qrcode_put(_bits, 0, min(_micro ? _version * 2 + 1 : 4, _capacity - array_length(_bits)));
    __qrcode_put(_bits, 0, min((8 - array_length(_bits) mod 8) mod 8, _capacity - array_length(_bits)));
    for (var _pad = 0xEC, _to = array_length(_bits); _to + 8 <= _capacity; _to += 8) { array_copy(_bits, _to, _byte_bits[_pad], 0, 8); _pad = 0xFD - _pad; }
    __qrcode_put(_bits, 0, _capacity - array_length(_bits));

    // 3. Error correction
    _bits = __qrcode_codewords(_bits, _version, _micro, _level);

    // 4. The modules, with the best mask
    var _geo = __qrcode_geometry(_version, _micro), _tables = _micro ? _state.micro_masks : _state.masks, _modules = undefined;
    if (_mask < 0 && _state.wide && !_micro) _mask = __qrcode_best_mask(_geo, _bits);
    if (_mask >= 0) _modules = __qrcode_masked(_geo, _bits, _tables[_mask]);
    else
    {
        var _least = __QRCODE_INF;
        for (var _m = 0; _m < array_length(_tables); _m++)
        {
            var _try = __qrcode_masked(_geo, _bits, _tables[_m]);
            var _p = _micro ? -__qrcode_micro_score(_try, _geo.size) : __qrcode_penalty(_try, _geo.size, _least);
            if (_p < _least) { _least = _p; _modules = _try; _mask = _m; }
        }
    }
    __qrcode_format(_geo, _modules, _level, _mask);
    var _code = new QRCode(_geo, _level, _mask);
    _code.bits_used = _used;
    _code.bits_capacity = _capacity;
    _code.segments = _summary;
    _code.__modules = _modules;
    if (_sequence != undefined) { _code.sequence_index = _sequence.index; _code.sequence_count = _sequence.count; }
    return _code;
}

/// { blocks, ecc (codewords per block), short_data (data codewords of a short block), shorts (how many are short; the rest have one more) }
function __qrcode_blocks(_version, _micro, _level)
{
    var _s = __qrcode_state();
    _level = max(_level, 0);
    if (_micro) return { blocks: 1, ecc: _s.micro_ecc[_version][_level], short_data: (_s.micro_bits[_version][_level] + 7) div 8, shorts: 1 };
    var _blocks = _s.blocks[_level][_version], _ecc = _s.ecc[_level][_version], _total = __qrcode_raw_bits(_version) div 8;
    return { blocks: _blocks, ecc: _ecc, short_data: _total div _blocks - _ecc, shorts: _blocks - _total mod _blocks };
}

/// Logarithms of the coefficients of the generator polynomial of a degree, highest power first, without the leading 1
function __qrcode_generator(_degree)
{
    var _s = __qrcode_state(), _exp = _s.exp, _log = _s.log;
    if (_s.generators[_degree] != undefined) return _s.generators[_degree];
    var _g = array_create(_degree, 0);
    _g[_degree - 1] = 1;
    for (var _i = 0; _i < _degree; _i++)
        for (var _j = 0; _j < _degree; _j++)
        {
            var _v = _g[_j] == 0 ? 0 : _exp[_log[_g[_j]] + _i];
            if (_j + 1 < _degree) _v = real(_v ^ _g[_j + 1]);
            _g[_j] = _v;
        }
    for (var _i = 0; _i < _degree; _i++) _g[_i] = _log[_g[_i]];
    _s.generators[_degree] = _g;
    return _g;
}

/// The _ecc error correction codewords of a block of data codewords
function __qrcode_remainder(_words, _at, _len, _ecc)
{
    // The remainder moves along one long array, which saves shifting it
    var _s = __qrcode_state(), _exp = _s.exp, _log = _s.log, _gen = __qrcode_generator(_ecc), _rem = array_create(_len + _ecc, 0), _out = array_create(_ecc, 0);
    array_copy(_rem, 0, _words, _at, _len);
    for (var _i = 0; _i < _len; _i++)
    {
        var _f = real(_rem[_i]);
        if (_f == 0) continue;
        _f = _log[_f];
        for (var _j = 0; _j < _ecc; _j++) _rem[_i + 1 + _j] = _rem[_i + 1 + _j] ^ _exp[_f + _gen[_j]];
    }
    for (var _j = 0; _j < _ecc; _j++) _out[_j] = real(_rem[_len + _j]);
    return _out;
}

/// The same, with the remainder in five numbers of six codewords each
function __qrcode_remainder_wide(_words, _at, _len, _ecc)
{
    // The generator polynomial times every value of the low and of the high four bits of a codeword, packed the same way
    var _s = __qrcode_state(), _table = _s.products[_ecc];
    if (_table == undefined)
    {
        var _exp = _s.exp, _log = _s.log, _gen = __qrcode_generator(_ecc);
        _table = array_create(32, undefined);
        for (var _i = 0; _i < 32; _i++)
        {
            var _v = _i < 16 ? _i : (_i - 16) * 16, _packed = array_create(5, 0);
            if (_v > 0) for (var _j = 0; _j < 30; _j++) _packed[_j div 6] = _packed[_j div 6] * 256 + (_j < _ecc ? _exp[_log[_v] + _gen[_j]] : 0);
            _table[_i] = _packed;
        }
        _s.products[_ecc] = _table;
    }
    var _a = 0, _b = 0, _c = 0, _d = 0, _e = 0;
    for (var _i = _at; _i < _at + _len; _i++)
    {
        var _f = _words[_i] ^ (_a >> 40), _low = _table[_f & 15], _high = _table[16 + (_f >> 4)];
        _a = (((_a & 0xFFFFFFFFFF) << 8) | (_b >> 40)) ^ _low[0] ^ _high[0];
        _b = (((_b & 0xFFFFFFFFFF) << 8) | (_c >> 40)) ^ _low[1] ^ _high[1];
        _c = (((_c & 0xFFFFFFFFFF) << 8) | (_d >> 40)) ^ _low[2] ^ _high[2];
        _d = (((_d & 0xFFFFFFFFFF) << 8) | (_e >> 40)) ^ _low[3] ^ _high[3];
        _e = ((_e & 0xFFFFFFFFFF) << 8) ^ _low[4] ^ _high[4];
    }
    var _packed = [_a, _b, _c, _d, _e], _out = array_create(_ecc, 0);
    for (var _j = 0; _j < _ecc; _j++) _out[_j] = real((_packed[_j div 6] >> (40 - (_j mod 6) * 8)) & 255);
    return _out;
}

/// Data bits -> the bits to place: the codewords of data, then those of error correction, taken from every block in turns
function __qrcode_codewords(_bits, _version, _micro, _level)
{
    var _s = __qrcode_state(), _b = __qrcode_blocks(_version, _micro, _level), _byte_bits = _s.byte_bits, _ecc = _b.ecc;
    var _count = array_length(_bits), _words = array_create((_count + 7) div 8, 0), _w = 0;
    for (var _i = 0; _i + 7 < _count; _i += 8)
        _words[_w++] = _bits[_i] * 128 + _bits[_i + 1] * 64 + _bits[_i + 2] * 32 + _bits[_i + 3] * 16 + _bits[_i + 4] * 8 + _bits[_i + 5] * 4 + _bits[_i + 6] * 2 + _bits[_i + 7];
    if (_count mod 8 == 4) _words[_w] = _bits[_count - 4] * 128 + _bits[_count - 3] * 64 + _bits[_count - 2] * 32 + _bits[_count - 1] * 16;

    // Reed-Solomon: the remainder of each block
    var _blocks = _b.blocks, _starts = array_create(_blocks, 0), _ecs = array_create(_blocks, undefined), _at = 0;
    for (var _k = 0; _k < _blocks; _k++)
    {
        var _len = _b.short_data + (_k >= _b.shorts ? 1 : 0);
        _starts[_k] = _at;
        _ecs[_k] = _s.wide ? __qrcode_remainder_wide(_words, _at, _len, _ecc) : __qrcode_remainder(_words, _at, _len, _ecc);
        _at += _len;
    }

    var _out = [], _o = 0, _short = _b.short_data;
    if (_micro)
    {
        for (var _j = 0; _j < _ecc; _j++) array_copy(_bits, _count + _j * 8, _byte_bits[_ecs[0][_j]], 0, 8);
        return _bits;
    }
    _out = array_create((_at + _ecc * _blocks) * 8, 0);
    for (var _i = 0; _i <= _short; _i++)
        for (var _k = (_i < _short ? 0 : _b.shorts); _k < _blocks; _k++)
        {
            array_copy(_out, _o, _bits, (_starts[_k] + _i) * 8, 8);
            _o += 8;
        }
    for (var _j = 0; _j < _ecc; _j++)
        for (var _k = 0; _k < _blocks; _k++)
        {
            array_copy(_out, _o, _byte_bits[_ecs[_k][_j]], 0, 8);
            _o += 8;
        }
    return _out;
}

/// What does not depend on the data: { version, micro, size, base (the fixed modules), fixed (1 where they are), late (the dark ones that
/// are only written after choosing a mask), order (the place of each bit), phase (its index in the 12 x 12 mask tables), open (made by
/// __qrcode_best_mask) }. The last ones used are kept
function __qrcode_geometry(_version, _micro)
{
    var _s = __qrcode_state(), _list = _s.geometry;
    for (var _i = 0; _i < array_length(_list); _i++) if (_list[_i].version == _version && _list[_i].micro == _micro) return _list[_i];

    var _n = _micro ? 9 + _version * 2 : 17 + _version * 4, _base = array_create(_n * _n, 0), _fixed = array_create(_n * _n, 0), _late = [], _v, _x, _y;
    // Timing patterns
    var _line = _micro ? 0 : 6;
    for (var _i = 0; _i < _n; _i++)
    {
        _v = 1 - _i mod 2;
        _base[_line * _n + _i] = _v;
        _base[_i * _n + _line] = _v;
        _fixed[_line * _n + _i] = 1;
        _fixed[_i * _n + _line] = 1;
    }
    // Finder patterns, with their light border
    var _centres = _micro ? [3, 3] : [3, 3, _n - 4, 3, 3, _n - 4];
    for (var _f = 0; _f < array_length(_centres); _f += 2)
        for (var _dy = -4; _dy <= 4; _dy++)
            for (var _dx = -4; _dx <= 4; _dx++)
            {
                var _d = max(abs(_dx), abs(_dy));
                _x = _centres[_f] + _dx;
                _y = _centres[_f + 1] + _dy;
                if (_x < 0 || _y < 0 || _x >= _n || _y >= _n) continue;
                _base[_y * _n + _x] = (_d == 2 || _d == 4) ? 0 : 1;
                _fixed[_y * _n + _x] = 1;
            }
    if (_micro)
        for (var _i = 1; _i <= 8; _i++) { _fixed[8 * _n + _i] = 1; _fixed[_i * _n + 8] = 1; } // format information
    else
    {
        // Alignment patterns
        if (_version >= 2)
        {
            var _a = _version div 7 + 2, _step = ((_version * 8 + _a * 3 + 5) div (_a * 4 - 4)) * 2, _pos = array_create(_a, 6);
            for (var _i = _a - 1; _i > 0; _i--) _pos[_i] = _n - 7 - (_a - 1 - _i) * _step;
            for (var _i = 0; _i < _a; _i++)
                for (var _j = 0; _j < _a; _j++)
                {
                    if ((_i == 0 && _j == 0) || (_i == 0 && _j == _a - 1) || (_i == _a - 1 && _j == 0)) continue; // finders are there
                    for (var _dy = -2; _dy <= 2; _dy++)
                        for (var _dx = -2; _dx <= 2; _dx++)
                        {
                            _v = (_pos[_i] + _dy) * _n + _pos[_j] + _dx;
                            _base[_v] = max(abs(_dx), abs(_dy)) == 1 ? 0 : 1;
                            _fixed[_v] = 1;
                        }
                }
        }
        // Version information
        if (_version >= 7)
        {
            var _rem = _version;
            repeat (12) _rem = _rem * 2 >= 4096 ? real((_rem * 2) ^ 0x1F25) : _rem * 2;
            _v = _version * 4096 + _rem;
            for (var _i = 0; _i < 18; _i++)
            {
                _x = _n - 11 + _i mod 3;
                _y = _i div 3;
                if (_v mod 2 == 1) array_push(_late, _y * _n + _x, _x * _n + _y);
                _fixed[_y * _n + _x] = 1;
                _fixed[_x * _n + _y] = 1;
                _v = _v div 2;
            }
        }
        // Format information, and the one module that is always dark
        for (var _i = 0; _i < 9; _i++) { _fixed[8 * _n + _i] = 1; _fixed[_i * _n + 8] = 1; }
        for (var _i = 1; _i <= 8; _i++) { _fixed[9 * _n - _i] = 1; _fixed[(_n - _i) * _n + 8] = 1; }
        array_push(_late, (_n - 8) * _n + 8);
    }
    // The data runs in strips of two columns, from the right, up and down in turns
    var _order = [], _phase = [], _k = 0, _up = true;
    for (var _right = _n - 1; _right >= 1; _right -= 2)
    {
        if (!_micro && _right == 6) _right = 5; // the timing pattern
        for (var _i = 0; _i < _n; _i++)
        {
            _y = _up ? _n - 1 - _i : _i;
            for (_x = _right; _x > _right - 2; _x--)
                if (_fixed[_y * _n + _x] == 0)
                {
                    _order[_k] = _y * _n + _x;
                    _phase[_k] = (_y mod 12) * 12 + _x mod 12;
                    _k++;
                }
        }
        _up = !_up;
    }
    var _g = { version: _version, micro: _micro, size: _n, base: _base, fixed: _fixed, late: _late, order: _order, phase: _phase, open: undefined };
    if (_s.geometry_cells + _n * _n > 60000) { _s.geometry = []; _s.geometry_cells = 0; }
    array_push(_s.geometry, _g);
    _s.geometry_cells += _n * _n;
    return _g;
}

/// The modules with one mask. The format and version information is still missing: the standard compares masks without it
function __qrcode_masked(_geo, _bits, _table)
{
    var _n = _geo.size, _order = _geo.order, _phase = _geo.phase, _count = array_length(_bits), _all = array_length(_order), _m = [];
    array_copy(_m, 0, _geo.base, 0, _n * _n);
    for (var _i = 0; _i < _count; _i++) _m[_order[_i]] = _bits[_i] == _table[_phase[_i]] ? 0 : 1;
    for (var _i = _count; _i < _all; _i++) _m[_order[_i]] = _table[_phase[_i]]; // up to 7 modules are left over
    return _m;
}

/// Writes the version and format information (level and mask, protected by a BCH code) into the array _m
function __qrcode_format(_geo, _m, _level, _mask)
{
    static _level_code = [1, 0, 3, 2];
    var _n = _geo.size, _late = _geo.late;
    for (var _i = 0; _i < array_length(_late); _i++) _m[@ _late[_i]] = 1;
    _level = max(_level, 0);
    var _v = _geo.micro ? __qrcode_state().micro_symbol[_geo.version][_level] * 4 + _mask : _level_code[_level] * 8 + _mask, _rem = _v;
    repeat (10) _rem = _rem * 2 >= 1024 ? real((_rem * 2) ^ 0x537) : _rem * 2;
    _v = real((_v * 1024 + _rem) ^ (_geo.micro ? 0x4445 : 0x5412));
    for (var _i = 0; _i < 15; _i++)
    {
        var _bit = _v mod 2;
        _v = _v div 2;
        if (_geo.micro)
        {
            if (_i < 8) _m[@ (_i + 1) * _n + 8] = _bit; else _m[@ 8 * _n + 15 - _i] = _bit;
            continue;
        }
        // lowest bit first: around the top left finder ...
        if (_i < 6) _m[@ _i * _n + 8] = _bit;
        else if (_i < 8) _m[@ (_i + 1) * _n + 8] = _bit;
        else if (_i == 8) _m[@ 8 * _n + 7] = _bit;
        else _m[@ 8 * _n + 14 - _i] = _bit;
        // ... and once more next to the other two
        if (_i < 8) _m[@ 9 * _n - 1 - _i] = _bit; else _m[@ (_n - 15 + _i) * _n + 8] = _bit;
    }
}

/// The penalty of a mask (ISO/IEC 18004, 7.8.3): long runs, 2 x 2 blocks, look-alikes of a finder pattern, too much dark or light.
/// Gives up once it is worse than _limit
function __qrcode_penalty(_m, _n, _limit)
{
    var _p = 0, _dark = 0, _cells = _n * _n;
    for (var _pass = 0; _pass < 2; _pass++)
    {
        var _step = _pass == 0 ? 1 : _n, _lines = _pass == 0 ? _n : 1;
        for (var _l = 0; _l < _n; _l++)
        {
            var _i = _l * _lines, _prev = _m[_i], _run = 1, _pairs = _pass == 0 && _l + 1 < _n;
            if (_pass == 0) _dark += _prev;
            for (var _c = 1; _c < _n; _c++)
            {
                _i += _step;
                var _v = _m[_i];
                if (_pass == 0) _dark += _v;
                if (_v == _prev)
                {
                    _run++;
                    if (_pairs && _m[_i + _n] == _v && _m[_i + _n - 1] == _v) _p += 3;
                    continue;
                }
                if (_run >= 5) _p += _run - 2;
                else if (_run == 3 && _prev == 1 && _c >= 5 && _c + 1 < _n && _m[_i + _step] == 1 && _m[_i - 5 * _step] == 1)
                {
                    // 1 0 1 1 1 0 1, from _c - 5 to _c + 1, with four light modules before or after it. The quiet zone is light
                    var _before = true, _after = true;
                    for (var _k = 2; _k <= 5; _k++)
                    {
                        if (_c - 4 - _k >= 0 && _m[_i - (4 + _k) * _step] == 1) _before = false;
                        if (_c + _k < _n && _m[_i + _k * _step] == 1) _after = false;
                    }
                    if (_before || _after) _p += 40;
                }
                _run = 1;
                _prev = _v;
            }
            if (_run >= 5) _p += _run - 2;
        }
        if (_p > _limit) return _p;
    }
    return _p + 10 * (abs(_dark * 20 - _cells * 10) div _cells);
}

/// The mask with the lowest penalty. The same rules as __qrcode_penalty, on rows and columns packed into numbers.
/// A number holds 52 modules of a line, the first one in the lowest bit, and answers for the 38 patterns that start at its bits 4 to 41: a
/// pattern looks at most 4 modules back and 10 ahead. Longer lines take several numbers. Outside the code there is only light
function __qrcode_best_mask(_geo, _bits)
{
    #macro __QRCODE_FULL 0xFFFFFFFFFFFFF
    #macro __QRCODE_OWN 0x3FFFFFFFFF0
    var _s = __qrcode_state(), _ones = _s.ones, _n = _geo.size, _parts = (_n + 37) div 38, _total = _n * _parts, _order = _geo.order, _count = array_length(_bits), _m = [];
    if (_s.mask_rows == undefined)
    {
        // Each mask's 12 rows and 12 columns, repeated over 63 bits
        _s.mask_rows = array_create(8, undefined);
        for (var _mask = 0; _mask < 8; _mask++)
        {
            var _lines = array_create(24, 0);
            for (var _l = 0; _l < 24; _l++)
            {
                var _v = 0;
                for (var _c = 11; _c >= 0; _c--) _v = _v * 2 + _s.masks[_mask][_l < 12 ? _l * 12 + _c : _c * 12 + _l - 12];
                _lines[_l] = _v | (_v << 12) | (_v << 24) | (_v << 36) | (_v << 48) | ((_v & 7) << 60);
            }
            _s.mask_rows[_mask] = _lines;
        }
    }
    if (_geo.open == undefined) _geo.open = __qrcode_pack(_geo.fixed, _n, _parts, 1, true); // where masks apply: the same in rows and columns

    // The code without a mask
    array_copy(_m, 0, _geo.base, 0, _n * _n);
    for (var _i = 0; _i < _count; _i++) if (_bits[_i] == 1) _m[_order[_i]] = 1;
    var _open = _geo.open, _raw = [__qrcode_pack(_m, _n, _parts, 1, false), __qrcode_pack(_m, _n, _parts, _n, false)];
    // Which modules of each part exist together with the next one in the line
    var _pairs = array_create(_parts, 0);
    for (var _k = 0; _k < _parts; _k++) for (var _j = 0; _j < 52; _j++) if (_k * 38 - 4 + _j >= 0 && _k * 38 - 4 + _j < _n - 1) _pairs[_k] += power(2, _j);

    var _best = 0, _least = __QRCODE_INF;
    for (var _mask = 0; _mask < 8; _mask++)
    {
        var _p = 0, _dark = 0, _pattern = _s.mask_rows[_mask];
        for (var _pass = 0; _pass < 2 && _p <= _least; _pass++)
        {
            var _from = _raw[_pass], _rows = _pass == 0;
            for (var _k = 0; _k < _parts; _k++)
            {
                var _shift = (_k * 38 + 8) mod 12, _pair = _pairs[_k], _above = 0, _above_same = 0, _v, _l12 = _pass * 12;
                for (var _i = _k; _i < _total; _i += _parts)
                {
                    var _x = _from[_i] ^ ((_pattern[_l12] >> _shift) & _open[_i]);
                    _l12 = _l12 mod 12 == 11 ? _l12 - 11 : _l12 + 1;
                    // runs: each module that equals the next four, and two more per run
                    var _same = (_x ^ (_x >> 1) ^ __QRCODE_FULL) & _pair, _five = _same & (_same >> 1);
                    _five = _five & (_five >> 2);
                    if (_five & __QRCODE_OWN != 0)
                    {
                        _v = (_five & __QRCODE_OWN) >> 4;
                        _p += _ones[_v & 1023] + _ones[(_v >> 10) & 1023] + _ones[(_v >> 20) & 1023] + _ones[_v >> 30];
                        _v = ((_five ^ (_five & (_five << 1))) & __QRCODE_OWN) >> 4;
                        _p += (_ones[_v & 1023] + _ones[(_v >> 10) & 1023] + _ones[(_v >> 20) & 1023] + _ones[_v >> 30]) * 2;
                    }
                    if (_rows)
                    {
                        // 2 x 2 blocks, with the row above
                        _v = (_same & _above_same & (_x ^ _above ^ __QRCODE_FULL) & __QRCODE_OWN) >> 4;
                        if (_v != 0) _p += (_ones[_v & 1023] + _ones[(_v >> 10) & 1023] + _ones[(_v >> 20) & 1023] + _ones[_v >> 30]) * 3;
                        _v = (_x & __QRCODE_OWN) >> 4;
                        _dark += _ones[_v & 1023] + _ones[(_v >> 10) & 1023] + _ones[(_v >> 20) & 1023] + _ones[_v >> 30];
                        _above = _x;
                        _above_same = _same;
                    }
                    // 1 0 1 1 1 0 1 with four light ones before or after
                    _v = _x & (_x >> 2) & (_x >> 3) & (_x >> 4) & (_x >> 6) & __QRCODE_OWN;
                    if (_v != 0)
                    {
                        var _light = _x ^ __QRCODE_FULL;
                        _v = _v & (_light >> 1) & (_light >> 5);
                        if (_v != 0)
                        {
                            _light = _light & (_light >> 1);
                            _light = _light & (_light >> 2);
                            // what the shift brings in at the top is outside the number: light too, unless the line goes on
                            _v = (_v & ((_light << 4) | (_light >> 7))) >> 4;
                            _p += (_ones[_v & 1023] + _ones[(_v >> 10) & 1023] + _ones[(_v >> 20) & 1023] + _ones[_v >> 30]) * 40;
                        }
                    }
                }
            }
        }
        if (_p > _least) continue;
        _p += 10 * (abs(_dark * 20 - _n * _n * 10) div (_n * _n));
        if (_p < _least) { _least = _p; _best = _mask; }
    }
    return _best;
}

/// Packs the rows (_step 1) or columns (_step _n) of the modules for __qrcode_best_mask: _parts numbers per line
function __qrcode_pack(_m, _n, _parts, _step, _invert)
{
    var _out = array_create(_n * _parts, 0), _other = _step == 1 ? _n : 1, _o = 0, _flip = _invert ? 1 : 0, _sign = _invert ? -1 : 1;
    for (var _l = 0; _l < _n; _l++)
        for (var _k = 0; _k < _parts; _k++)
        {
            var _first = _k * 38 - 4, _low = max(_first, 0), _i = min(_first + 51, _n - 1), _v = 0, _c = _l * _other + _i * _step;
            for (; _i - 3 >= _low; _i -= 4)
            {
                _v = _v * 16 + (_flip + _sign * _m[_c]) * 8 + (_flip + _sign * _m[_c - _step]) * 4 + (_flip + _sign * _m[_c - 2 * _step]) * 2 + _flip + _sign * _m[_c - 3 * _step];
                _c -= 4 * _step;
            }
            for (; _i >= _low; _i--) { _v = _v * 2 + _flip + _sign * _m[_c]; _c -= _step; }
            _out[_o++] = _first < 0 ? _v * 16 : _v;
        }
    return _out;
}

/// Micro QR: the mask with the most dark modules on the right and bottom edges is the best
function __qrcode_micro_score(_m, _n)
{
    var _right = 0, _bottom = 0;
    for (var _i = 1; _i < _n; _i++) { _right += _m[_i * _n + _n - 1]; _bottom += _m[(_n - 1) * _n + _i]; }
    return min(_right, _bottom) * 16 + max(_right, _bottom);
}
