// GMQRCode unattended autotest (GMQRCODE_AUTOTEST=1, the argument -qrcode_autotest, or ?qrcode_autotest=1 in a browser).
//
// "speed":     how long a code takes
// "api":       options, limits and errors
// "text":      the links, Wi-Fi, contacts and events, letter by letter
// "reference": datafiles/qrcode_reference.txt, codes made by two other encoders, module by module (tools/make_reference.py)
// "draw":      pixels, styles and their warnings. The pictures are saved with what they say: tools/check_pictures.py reads them with two
//              decoders that have nothing to do with this library
// Then it visits every demo room, saves a screenshot of each (not in browsers) and quits.
// Output in the save folder (a browser posts it to the test server): gmqrcode_autotest_log.txt, "done pass=N fail=M" last,
// gmqrcode_autotest_pictures.txt and gmqrcode_autotest_*.png

function at_web() { return os_browser != browser_not_a_browser; }

function at_log(_line)
{
    show_debug_message("[GMQRCode autotest] " + _line);
    array_push(global.at.lines, _line);
    if (!at_web()) at_append("gmqrcode_autotest_log.txt", _line);
}

function at_append(_file, _line)
{
    var _f = file_text_open_append(_file);
    file_text_write_string(_f, _line);
    file_text_writeln(_f);
    file_text_close(_f);
}

/// A file for the test server of tools/web
function at_post(_name, _text)
{
    var _headers = ds_map_create();
    ds_map_add(_headers, "Content-Type", "text/plain");
    http_request("/save?name=" + _name, "POST", _headers, _text);
    ds_map_destroy(_headers);
}

function at_check(_name, _ok, _detail = "")
{
    if (_ok) { global.at.pass++; return; }
    global.at.fail++;
    at_log("FAIL " + global.at.suite + ": " + _name + "  (" + string(_detail) + ")");
}

function at_equal(_name, _got, _want)
{
    at_check(_name, string(_got) == string(_want), "got " + string(_got) + ", expected " + string(_want));
}

function qrcode_autotest_begin()
{
    global.at = { pass: 0, fail: 0, suite: "", lines: [], refs: [], steps: [], index: 0, suite_pass: 0, suite_fail: 0, pictures: [], draw: undefined, wait: 0, rooms: [rm_qrcode_text, rm_qrcode_style, rm_qrcode_content, rm_qrcode_split] };
    if (!at_web()) { file_delete("gmqrcode_autotest_log.txt"); file_delete("gmqrcode_autotest_pictures.txt"); }
    exception_unhandled_handler(function(_x)
    {
        at_log("FAIL unhandled exception: " + string(_x.longMessage));
        at_log("done pass=" + string(global.at.pass) + " fail=" + string(global.at.fail + 1));
        at_finish();
        return 1;
    });
    var _os = at_web() ? "html5" : (os_type == os_windows ? "windows" : (os_type == os_macosx ? "macos" : (os_type == os_linux ? "linux" : string(os_type))));
    at_log(qrcode_get_version() + " autotest on " + _os);

    var _f = file_text_open_read("qrcode_reference.txt"), _s = global.at.steps;
    while (!file_text_eof(_f))
    {
        var _l = file_text_readln(_f);
        if (string_length(_l) > 5) array_push(global.at.refs, _l);
    }
    file_text_close(_f);
    array_push(_s, ["speed", at_speed]);
    array_push(_s, ["api", at_api]);
    array_push(_s, ["text", at_texts]);
    for (var _i = 0; _i < array_length(global.at.refs); _i++) array_push(_s, ["reference", at_reference, global.at.refs[_i]]);
    array_push(_s, ["draw", at_pixels], ["draw", at_styles], ["draw", at_pictures], ["draw", at_direct]);
    for (var _i = 0; _i < 4; _i++) array_push(_s, ["rooms", at_room, _i], ["rooms", at_screen, _i]);
    array_push(_s, ["end", at_end]);
}

/// Runs steps for up to 100 ms, then lets the frame go on
function qrcode_autotest_step()
{
    var _a = global.at, _t = current_time;
    if (_a.wait > 0) { _a.wait--; return; }
    while (_a.index < array_length(_a.steps) && current_time - _t < 100 && _a.wait == 0 && _a.draw == undefined)
    {
        var _step = _a.steps[_a.index++], _run = _step[1];
        if (_step[0] != _a.suite)
        {
            if (_a.suite != "") at_log(_a.suite + ": " + string(_a.pass - _a.suite_pass) + " passed, " + string(_a.fail - _a.suite_fail) + " failed");
            _a.suite = _step[0];
            _a.suite_pass = _a.pass;
            _a.suite_fail = _a.fail;
        }
        if (array_length(_step) > 2) _run(_step[2]); else _run();
    }
}

function qrcode_autotest_draw()
{
    var _d = global.at.draw;
    if (_d == undefined) return;
    _d();
    global.at.draw = undefined;
}

function at_end()
{
    var _a = global.at;
    if (at_web()) at_post("gmqrcode_autotest_pictures.txt", string_join_ext("\n", _a.pictures));
    else for (var _i = 0; _i < array_length(_a.pictures); _i++) at_append("gmqrcode_autotest_pictures.txt", _a.pictures[_i]);
    at_log("done pass=" + string(_a.pass) + " fail=" + string(_a.fail));
    at_finish();
}

function at_finish()
{
    if (at_web()) at_post("gmqrcode_autotest_log.txt", string_join_ext("\n", global.at.lines));
    else game_end();
}

// ---------------------------------------------------------------------------------------------------------------------
// speed
// ---------------------------------------------------------------------------------------------------------------------

function at_speed()
{
    static _list = [[1, "HELLO WORLD"], [1, "https://play.example/join?room=K7QX"], [5, ""], [10, ""], [20, ""], [30, ""], [40, ""]];
    // How fast this computer is right now, to compare the times below with
    var _best = __QRCODE_INF;
    repeat (3)
    {
        var _t0 = get_timer(), _x = 0;
        for (var _i = 0; _i < 100000; _i++) _x += _i;
        _best = min(_best, get_timer() - _t0);
    }
    at_log("SPEED 100000 turns of a loop with one sum: " + string_format(_best / 1000, 1, 2) + " ms");
    var _first = get_timer();
    qrcode_create("https://play.example/join?room=K7QX");
    at_log("SPEED the very first code, with all the tables to make: " + string_format((get_timer() - _first) / 1000, 1, 2) + " ms");
    for (var _i = 0; _i < array_length(_list); _i++)
    {
        var _v = _list[_i][0], _text = _list[_i][1], _o = new QRCodeOptions(), _code = undefined, _line = "";
        _o.version_min = _v;
        if (_text == "") _text = string_repeat("a", qrcode_get_capacity(_v, QRCodeLevel.Medium, QRCodeMode.Bytes));
        for (var _mode = 0; _mode < 2; _mode++)
        {
            _o.mask = _mode == 0 ? -1 : 0;
            qrcode_create(_text, _o);
            _best = __QRCODE_INF;
            repeat (_v < 10 ? 20 : 3)
            {
                var _t = get_timer();
                _code = qrcode_create(_text, _o);
                _best = min(_best, get_timer() - _t);
            }
            _line += string_format(_best / 1000, 1, 2) + (_mode == 0 ? " ms, " : " ms with a given mask");
        }
        at_log("SPEED version " + string(_code.version) + " (" + string(string_length(_text)) + " characters): " + _line);
    }
}

// ---------------------------------------------------------------------------------------------------------------------
// api
// ---------------------------------------------------------------------------------------------------------------------

function at_fails(_name, _result, _code)
{
    at_check(_name, _result == undefined && qrcode_last_error_code() == _code && qrcode_last_error() != "", "error " + string(qrcode_last_error_code()) + " " + qrcode_last_error());
}

function at_api()
{
    var _o, _c, _l, _b, _same;
    at_equal("no error yet", qrcode_last_error_code(), QRCodeError.Ok);
    at_fails("text: a number", qrcode_create(123), QRCodeError.InvalidArgument);
    at_fails("text: undefined", qrcode_create(undefined), QRCodeError.InvalidArgument);
    at_fails("options: not options", qrcode_create("a", { level: 1 }), QRCodeError.InvalidArgument);
    _o = new QRCodeOptions(); _o.level = 4;
    at_fails("options: level", qrcode_create("a", _o), QRCodeError.InvalidArgument);
    _o = new QRCodeOptions(); _o.version_max = 41;
    at_fails("options: version over 40", qrcode_create("a", _o), QRCodeError.InvalidArgument);
    _o = new QRCodeOptions(); _o.version_min = 9; _o.version_max = 5;
    at_fails("options: versions out of order", qrcode_create("a", _o), QRCodeError.InvalidArgument);
    _o = new QRCodeOptions(); _o.mask = 8;
    at_fails("options: mask", qrcode_create("a", _o), QRCodeError.InvalidArgument);
    _o = new QRCodeOptions(); _o.micro = QRCodeMicro.Only; _o.mask = 4;
    at_fails("options: mask of Micro QR", qrcode_create("1", _o), QRCodeError.InvalidArgument);

    // limits
    _o = new QRCodeOptions(); _o.version_max = 2; _o.mask = 0;
    at_fails("too long for version 2", qrcode_create(string_repeat("a", 50), _o), QRCodeError.TooLong);
    _o = new QRCodeOptions(); _o.level = QRCodeLevel.Low; _o.mask = 0;
    _c = qrcode_create(string_repeat("7", 7089), _o);
    at_check("7089 digits fit", _c != undefined && _c.version == 40 && _c.size == 177, qrcode_last_error());
    at_fails("7090 digits do not", qrcode_create(string_repeat("7", 7090), _o), QRCodeError.TooLong);
    at_check("2953 bytes fit", qrcode_create(string_repeat("a", 2953), _o) != undefined, qrcode_last_error());
    at_fails("2954 bytes do not", qrcode_create(string_repeat("a", 2954), _o), QRCodeError.TooLong);

    // what comes back
    _c = qrcode_create("");
    at_check("an empty text", _c != undefined && _c.version == 1 && _c.bits_used == 0, qrcode_last_error());
    _c = qrcode_create("HELLO");
    at_check("is_code", qrcode_is_code(_c) && !qrcode_is_code(undefined) && !qrcode_is_code({}) && !qrcode_is_code("a"));
    at_equal("level goes up for free", _c.level, QRCodeLevel.High);
    at_check("finder corner", qrcode_get_module(_c, 0, 0) && !qrcode_get_module(_c, 1, 1) && qrcode_get_module(_c, 2, 2));
    at_check("outside is light", !qrcode_get_module(_c, -1, 0) && !qrcode_get_module(_c, 0, 21) && !qrcode_get_module(_c, 21, 0));
    _o = new QRCodeOptions(); _o.boost_level = false;
    at_equal("level stays without boost", qrcode_create("HELLO", _o).level, QRCodeLevel.Medium);
    _o.version_min = 7;
    at_equal("version_min", qrcode_create("HELLO", _o).version, 7);
    _b = qrcode_create_module_buffer(_c);
    _same = buffer_get_size(_b) == 441;
    for (var _i = 0; _i < 441 && _same; _i++) _same = buffer_read(_b, buffer_u8) == (qrcode_get_module(_c, _i mod 21, _i div 21) ? 1 : 0);
    at_check("module buffer", _same);
    buffer_delete(_b);
    _l = string_split(qrcode_to_text(_c, "#", "."), "\n");
    at_check("to_text", array_length(_l) == 30 && _l[0] == string_repeat(".", 29) && string_copy(_l[4], 1, 12) == "....#######." && _l[29] == "", _l[4]);
    at_equal("to_text of nothing", qrcode_to_text(undefined), "");
    at_fails("module buffer of nothing", qrcode_create_module_buffer(undefined), QRCodeError.InvalidArgument);

    // modes
    _c = qrcode_create("HELLO world 1234567890123");
    at_check("mixed modes", array_length(_c.segments) >= 2, json_stringify(_c.segments));
    _l = qrcode_create("12345").segments;
    at_check("digits go together", array_length(_l) == 1 && _l[0].mode == QRCodeMode.Numeric && _l[0].count == 5);
    at_equal("kanji", qrcode_create("日本").segments[0].mode, QRCodeMode.Kanji);
    _o = new QRCodeOptions(); _o.kanji = false;
    at_equal("kanji off", qrcode_create("日本", _o).segments[0].mode, QRCodeMode.Bytes);
    at_equal("kanji and emoji: all UTF-8", qrcode_create("日本🎮").segments[0].mode, QRCodeMode.Bytes);
    at_equal("UTF-8 length", qrcode_create("ñ🎮").segments[0].count, 6);
    _o = new QRCodeOptions(); _o.eci = true;
    _c = qrcode_create("ñandú", _o);
    at_check("eci", _c.segments[0].mode == QRCodeMode.Eci && _c.segments[1].mode == QRCodeMode.Bytes);
    at_equal("eci is not needed for ASCII", qrcode_create("nandu", _o).segments[0].mode, QRCodeMode.Bytes);
    at_fails("segment: a letter in Numeric", qrcode_segment(QRCodeMode.Numeric, "12a"), QRCodeError.InvalidArgument);
    at_fails("segment: lower case in Alphanumeric", qrcode_segment(QRCodeMode.Alphanumeric, "abc"), QRCodeError.InvalidArgument);
    at_fails("segment: mode", qrcode_segment(9, "abc"), QRCodeError.InvalidArgument);
    at_fails("segment: eci number", qrcode_segment_eci(-1), QRCodeError.InvalidArgument);
    at_fails("segments: with a hole", qrcode_create_segments([undefined]), QRCodeError.InvalidArgument);
    at_fails("segments: not an array", qrcode_create_segments("a"), QRCodeError.InvalidArgument);

    // Micro QR
    _o = new QRCodeOptions(); _o.micro = QRCodeMicro.Prefer;
    _c = qrcode_create("12345", _o);
    at_check("micro when it fits", _c.micro && _c.version == 2 && _c.size == 13, _c.version);
    at_check("micro: a normal one when not", !qrcode_create("a text that is longer", _o).micro);
    _o.level = QRCodeLevel.None;
    _c = qrcode_create("12345", _o);
    at_check("micro M1", _c.micro && _c.version == 1 && _c.level == QRCodeLevel.None && _c.size == 11, _c.version);
    _o.micro = QRCodeMicro.Only; _o.level = QRCodeLevel.Low;
    at_fails("micro only: too long", qrcode_create("a text that is longer", _o), QRCodeError.TooLong);
    _o.level = QRCodeLevel.High;
    at_fails("micro only: no level High", qrcode_create("1", _o), QRCodeError.TooLong);
    _o.level = QRCodeLevel.Low; _o.eci = true;
    at_fails("micro only: no ECI", qrcode_create("ñ", _o), QRCodeError.Unsupported);
    at_equal("micro capacity", qrcode_get_capacity(4, QRCodeLevel.Low, QRCodeMode.Bytes, true), 15);
    at_equal("micro capacity, digits", qrcode_get_capacity(4, QRCodeLevel.Low, QRCodeMode.Numeric, true), 35);
    at_equal("micro capacity, none", qrcode_get_capacity(1, QRCodeLevel.Low, QRCodeMode.Bytes, true), 0);

    // bytes
    _b = buffer_create(10, buffer_fixed, 1);
    buffer_write(_b, buffer_u32, 0x00FF8001);
    at_check("bytes", qrcode_create_bytes(_b).segments[0].count == 10 && buffer_tell(_b) == 4, "the buffer's position moved");
    at_equal("bytes: part", qrcode_create_bytes(_b, 2, 3).segments[0].count, 3);
    at_fails("bytes: past the end", qrcode_create_bytes(_b, 8, 3), QRCodeError.InvalidArgument);
    buffer_delete(_b);
    at_fails("bytes: no buffer", qrcode_create_bytes(undefined), QRCodeError.InvalidArgument);

    // several codes
    _o = new QRCodeOptions(); _o.version_max = 5; _o.mask = 0;
    at_equal("split: one is enough", array_length(qrcode_create_split("short", _o)), 1);
    var _text = "";
    for (var _i = 0; _i < 60; _i++) _text += string(_i) + " ñ ";
    _l = qrcode_create_split(_text, _o);
    _same = is_array(_l) && array_length(_l) > 1;
    for (var _i = 0; _same && _i < array_length(_l); _i++) _same = _l[_i].version == _l[0].version && _l[_i].level == _l[0].level && _l[_i].sequence_index == _i && _l[_i].sequence_count == array_length(_l) && _l[_i].version <= 5;
    at_check("split: as few as possible", _same, qrcode_last_error());
    at_equal("split: exactly 5", array_length(qrcode_create_split(_text, _o, 5)), 5);
    at_fails("split: more than 16", qrcode_create_split(string_repeat("a", 5000), _o), QRCodeError.TooManyCodes);
    at_fails("split: does not fit 2", qrcode_create_split(string_repeat("a", 500), _o, 2), QRCodeError.TooLong);
    at_fails("split: 17 codes", qrcode_create_split(_text, _o, 17), QRCodeError.InvalidArgument);
    at_fails("split: 3 codes, 2 letters", qrcode_create_split("ab", _o, 3), QRCodeError.InvalidArgument);
}

// ---------------------------------------------------------------------------------------------------------------------
// text
// ---------------------------------------------------------------------------------------------------------------------

function at_texts()
{
    at_equal("link", qrcode_text_link("https://a.example/join", [["room", "K7 QX"], ["name", "Ana & Leo"], ["n", 2]]), "https://a.example/join?room=K7%20QX&name=Ana%20%26%20Leo&n=2");
    at_equal("link: has parameters", qrcode_text_link("https://a.example/?a=1", [["b", "ñ"]]), "https://a.example/?a=1&b=%C3%B1");
    at_equal("link: before the #", qrcode_text_link("https://a.example/#top", [["b", "#"]]), "https://a.example/?b=%23#top");
    at_equal("link: ends in ?", qrcode_text_link("https://a.example/?", [["b", 1]]), "https://a.example/?b=1");
    at_equal("link: struct", qrcode_text_link("https://a.example", { room: "A" }), "https://a.example?room=A");
    at_equal("link: alone", qrcode_text_link("https://a.example/á b%20c"), "https://a.example/%C3%A1%20b%20c");
    at_equal("escape: emoji", qrcode_text_escape_link("🎮"), "%F0%9F%8E%AE");
    at_equal("wifi", qrcode_text_wifi("Home", "secret"), "WIFI:T:WPA;S:Home;P:secret;;");
    at_equal("wifi: escaped", qrcode_text_wifi("a;b,c", "x\\y:z\"w"), "WIFI:T:WPA;S:a\\;b\\,c;P:x\\\\y\\:z\\\"w;;");
    at_equal("wifi: open", qrcode_text_wifi("Bar"), "WIFI:T:nopass;S:Bar;;");
    at_equal("wifi: hidden", qrcode_text_wifi("H", "p", QRCodeWifi.Sae, true), "WIFI:T:SAE;S:H;P:p;H:true;;");
    at_equal("phone", qrcode_text_phone("+34 (600) 123-456"), "tel:+34600123456");
    at_equal("sms", qrcode_text_sms("+1 555 0100", "Hi: there"), "SMSTO:+15550100:Hi: there");
    at_equal("email", qrcode_text_email("a@b.example", "Hi & bye", "Line 1\nLine 2"), "mailto:a@b.example?subject=Hi%20%26%20bye&body=Line%201%0D%0ALine%202");
    at_equal("email: only a body", qrcode_text_email("a@b.example", "", "x"), "mailto:a@b.example?body=x");
    at_equal("location", qrcode_text_location(40.416775, -3.7), "geo:40.416775,-3.7");
    at_equal("location: zero", qrcode_text_location(0, 0), "geo:0.0,0.0");

    var _c = new QRCodeContact(), _n = "\r\n";
    _c.first_name = "Ana"; _c.last_name = "O;Neil"; _c.organization = "Games, Inc."; _c.mobile = "+1 555 0100"; _c.email = "a@b.example"; _c.link = "https://b.example/?a;b"; _c.street = "Main 1"; _c.city = "X"; _c.note = "a\nb\\c";
    at_equal("vCard", qrcode_text_contact(_c), "BEGIN:VCARD" + _n + "VERSION:3.0" + _n + "N:O\\;Neil;Ana;;;" + _n + "FN:Ana O\\;Neil" + _n + "ORG:Games\\, Inc." + _n + "TEL;TYPE=CELL:+15550100" + _n
        + "EMAIL:a@b.example" + _n + "URL:https://b.example/?a;b" + _n + "ADR:;;Main 1;X;;;" + _n + "NOTE:a\\nb\\\\c" + _n + "END:VCARD");
    at_equal("MeCard", qrcode_text_contact(_c, true), "MECARD:N:O\\;Neil,Ana;ORG:Games\\, Inc.;TEL:+15550100;EMAIL:a@b.example;URL:https\\://b.example/?a\\;b;ADR:Main 1 X;NOTE:a\nb\\\\c;;");
    _c = new QRCodeContact(); _c.organization = "Arcade";
    at_equal("vCard: a company", qrcode_text_contact(_c), "BEGIN:VCARD" + _n + "VERSION:3.0" + _n + "N:;;;;" + _n + "FN:Arcade" + _n + "ORG:Arcade" + _n + "END:VCARD");

    var _e = new QRCodeEvent(), _zone = date_get_timezone();
    at_equal("event: no start", qrcode_text_event(_e), "");
    date_set_timezone(timezone_utc);
    _e.title = "Party; now"; _e.start_time = date_create_datetime(2027, 3, 20, 20, 5, 9); _e.end_time = date_create_datetime(2027, 3, 20, 23, 30, 0); _e.place = "A, B";
    var _want = "BEGIN:VCALENDAR" + _n + "VERSION:2.0" + _n + "BEGIN:VEVENT" + _n + "SUMMARY:Party\\; now" + _n + "DTSTART:20270320T200509Z" + _n + "DTEND:20270320T233000Z" + _n + "LOCATION:A\\, B" + _n + "END:VEVENT" + _n + "END:VCALENDAR";
    at_equal("event: UTC", qrcode_text_event(_e), _want);
    date_set_timezone(timezone_local);
    at_equal("event: UTC, from local time", qrcode_text_event(_e), _want);
    // Local midday of the 1st of January. Its UTC hour depends on the computer, and must be the one the clock functions give
    var _t = date_create_datetime(2027, 1, 1, 12, 0, 0);
    _e.start_time = _t; _e.end_time = undefined; _e.local_time = true;
    at_check("event: local time", string_pos("DTSTART:20270101T120000" + _n, qrcode_text_event(_e)) > 0, qrcode_text_event(_e));
    date_set_timezone(timezone_utc);
    var _hour = date_get_hour(_t);
    date_set_timezone(timezone_local);
    at_log("local midday is " + string(_hour) + ":00 UTC here");
    _e.local_time = false;
    at_check("event: local midday in UTC", string_pos("T" + (_hour < 10 ? "0" : "") + string(_hour) + "0000Z", qrcode_text_event(_e)) > 0, qrcode_text_event(_e));
    _e.all_day = true; _e.end_time = date_create_datetime(2027, 1, 31, 0, 0, 0);
    at_check("event: whole days", string_pos("DTSTART;VALUE=DATE:20270101" + _n + "DTEND;VALUE=DATE:20270201" + _n, qrcode_text_event(_e)) > 0, qrcode_text_event(_e));
    at_equal("the time zone is put back", date_get_timezone(), timezone_local);
    date_set_timezone(_zone);
}

// ---------------------------------------------------------------------------------------------------------------------
// reference
// ---------------------------------------------------------------------------------------------------------------------

function at_options(_j)
{
    var _o = new QRCodeOptions(), _n = variable_struct_get_names(_j);
    for (var _i = 0; _i < array_length(_n); _i++) variable_struct_set(_o, _n[_i], variable_struct_get(_j, _n[_i]));
    return _o;
}

function at_compare(_name, _code, _r)
{
    if (_code == undefined) { at_check(_name, false, "no code: " + qrcode_last_error()); return; }
    if (_code.size != _r.size || _code.version != _r.version || _code.mask != _r.mask)
    {
        at_check(_name, false, "size " + string(_code.size) + " version " + string(_code.version) + " mask " + string(_code.mask) + ", expected " + string(_r.size) + " " + string(_r.version) + " " + string(_r.mask));
        return;
    }
    var _b = buffer_base64_decode(_r.modules), _n = _r.size, _bad = 0, _first = "", _bits = 0;
    for (var _i = 0; _i < _n * _n; _i++)
    {
        if (_i mod 8 == 0) _bits = buffer_read(_b, buffer_u8);
        if (qrcode_get_module(_code, _i mod _n, _i div _n) != (_bits >= 128))
        {
            if (_bad == 0) _first = string(_i mod _n) + "," + string(_i div _n);
            _bad++;
        }
        _bits = (_bits mod 128) * 2;
    }
    buffer_delete(_b);
    at_check(_name, _bad == 0, string(_bad) + " modules differ, the first at " + _first);
}

function at_reference(_line)
{
    var _r = json_parse(_line), _code, _o;
    switch (_r.kind)
    {
        case "code":
            _o = at_options(_r.options);
            at_compare(_r.name, qrcode_create(_r.text, _o), _r);
            // the other way of working, where it is not too slow
            if (!at_web() && _r.version < 12)
            {
                __qrcode_state().wide = false;
                at_compare(_r.name + " one by one", qrcode_create(_r.text, _o), _r);
                __qrcode_state().wide = true;
            }
            break;
        case "segments":
            var _s = [];
            for (var _i = 0; _i < array_length(_r.segments); _i++)
                array_push(_s, _r.segments[_i][0] == QRCodeMode.Eci ? qrcode_segment_eci(_r.segments[_i][1]) : qrcode_segment(_r.segments[_i][0], _r.segments[_i][1]));
            at_compare(_r.name, qrcode_create_segments(_s, at_options(_r.options)), _r);
            break;
        case "bytes":
            // as numbers: in HTML5 buffer_base64_decode gives an empty buffer for "tQ=="
            var _b = buffer_create(array_length(_r.bytes), buffer_fixed, 1);
            for (var _i = 0; _i < array_length(_r.bytes); _i++) buffer_write(_b, buffer_u8, _r.bytes[_i]);
            at_compare(_r.name, qrcode_create_bytes(_b, 0, -1, at_options(_r.options)), _r);
            buffer_delete(_b);
            break;
        case "split":
            var _l = qrcode_create_split(_r.text, at_options(_r.options), _r.count);
            at_check(_r.name + " count", is_array(_l) && array_length(_l) == _r.count, qrcode_last_error());
            if (is_array(_l) && _r.index < array_length(_l))
            {
                at_compare(_r.name + " #" + string(_r.index), _l[_r.index], _r);
                at_check(_r.name + " sequence", _l[_r.index].sequence_index == _r.index && _l[_r.index].sequence_count == _r.count);
            }
            break;
        case "best":
            _o = new QRCodeOptions();
            _o.level = QRCodeLevel.Low;
            _o.mask = 0;
            _o.version_min = _r.version;
            _code = qrcode_create(_r.text, _o);
            at_check(_r.name, _code != undefined && _code.bits_used == _r.bits, _code == undefined ? qrcode_last_error() : string(_code.bits_used) + " bits, expected " + string(_r.bits));
            break;
        case "best_micro":
            at_equal(_r.name, __qrcode_segment_best(__qrcode_items_from_text(_r.text, true), 0, _r.version, true, 1000, false).bits, _r.bits);
            break;
        case "capacity":
            for (var _i = 0; _i < array_length(_r.table); _i++)
                for (var _m = 0; _m < 4; _m++) at_equal("capacity " + string(_r.table[_i]), qrcode_get_capacity(_r.table[_i][0], _r.table[_i][1], _m), _r.table[_i][2 + _m]);
            break;
    }
}

// ---------------------------------------------------------------------------------------------------------------------
// draw
// ---------------------------------------------------------------------------------------------------------------------

/// Two RGBA buffers: how many pixels are more than _by apart in a channel
function at_different(_a, _b, _by)
{
    var _n = buffer_get_size(_a), _bad = 0;
    if (buffer_get_size(_b) != _n) return _n;
    buffer_seek(_a, buffer_seek_start, 0);
    buffer_seek(_b, buffer_seek_start, 0);
    repeat (_n div 4)
    {
        var _p = buffer_read(_a, buffer_u32), _q = buffer_read(_b, buffer_u32);
        if (_p == _q) continue;
        repeat (4)
        {
            if (abs(_p mod 256 - _q mod 256) > _by) { _bad++; break; }
            _p = _p div 256;
            _q = _q div 256;
        }
    }
    return _bad;
}

function at_surface_buffer(_s)
{
    var _b = buffer_create(surface_get_width(_s) * surface_get_height(_s) * 4, buffer_fixed, 1);
    buffer_get_surface(_b, _s, 0);
    return _b;
}

/// What the graphics card draws against what qrcode_create_buffer makes without it
function at_pixels()
{
    var _styles = [undefined, new QRCodeStyle(), new QRCodeStyle(), new QRCodeStyle()], _codes = [qrcode_create("HELLO"), qrcode_create("https://play.example/join?room=K7QX"), undefined], _o = new QRCodeOptions(), _a, _b;
    _o.micro = QRCodeMicro.Only;
    _codes[2] = qrcode_create("12345", _o);
    _styles[1].dark = make_colour_rgb(20, 60, 130);
    _styles[1].light = make_colour_rgb(250, 240, 200);
    _styles[1].finder = make_colour_rgb(150, 20, 10);
    _styles[2].quiet_zone = 1;
    _styles[3].quiet_zone = 0;
    for (var _c = 0; _c < 3; _c++)
        for (var _s = 0; _s < 4; _s++)
            for (var _m = 1; _m <= 5; _m += 2)
            {
                var _name = "pixels " + string(_c) + " " + string(_s) + " x" + string(_m), _surface = qrcode_create_surface(_codes[_c], _m, _styles[_s]);
                if (_surface == undefined) { at_check(_name, false, qrcode_last_error()); continue; }
                _a = at_surface_buffer(_surface);
                _b = qrcode_create_buffer(_codes[_c], _m, _styles[_s]);
                at_equal(_name, at_different(_a, _b, 2), 0);
                at_equal(_name + " width", surface_get_width(_surface), qrcode_get_width(_codes[_c], _m, _styles[_s]));
                buffer_delete(_a);
                // and without the shader, which has no colour for the corners
                if (_s != 1)
                {
                    __qrcode_draw_state().no_shader = true;
                    var _plain = qrcode_create_surface(_codes[_c], _m, _styles[_s]);
                    __qrcode_draw_state().no_shader = false;
                    _a = at_surface_buffer(_plain);
                    at_equal(_name + " without shader", at_different(_a, _b, 2), 0);
                    buffer_delete(_a);
                    surface_free(_plain);
                }
                buffer_delete(_b);
                surface_free(_surface);
            }
    var _sprite = qrcode_create_sprite(_codes[0], 4, undefined, 7, 9);
    at_check("sprite", sprite_exists(_sprite) && sprite_get_width(_sprite) == 116 && sprite_get_xoffset(_sprite) == 7 && sprite_get_yoffset(_sprite) == 9);
    sprite_delete(_sprite);
    // more codes than the textures that are kept
    var _many = [];
    for (var _i = 0; _i < 40; _i++)
    {
        array_push(_many, qrcode_create(string(_i)));
        surface_free(qrcode_create_surface(_many[_i], 1));
    }
    at_equal("textures kept", array_length(__qrcode_draw_state().sprites), 32);
    var _again = qrcode_create_surface(_many[0], 1);
    _a = at_surface_buffer(_again);
    _b = qrcode_create_buffer(_many[0], 1);
    at_equal("one that was let go", at_different(_a, _b, 2), 0);
    buffer_delete(_a);
    buffer_delete(_b);
    surface_free(_again);
    qrcode_draw_flush();
    at_equal("flush", array_length(__qrcode_draw_state().sprites), 0);
}

function at_warns(_name, _check, _kind)
{
    var _found = false;
    for (var _i = 0; _i < array_length(_check.warnings); _i++) if (_check.warnings[_i].kind == _kind) _found = true;
    at_check("warning: " + _name, _found && !_check.ok, json_stringify(_check));
}

function at_styles()
{
    var _o = new QRCodeOptions(), _s = new QRCodeStyle(), _code, _check;
    _o.level = QRCodeLevel.High;
    _code = qrcode_create("https://play.example/join?room=K7QX", _o);
    _check = qrcode_check_style(_code, _s, 400);
    at_check("the default is fine", _check.ok && _check.contrast > 0.99 && _check.damage == 0, json_stringify(_check));
    _s.dark = make_colour_rgb(150, 190, 220);
    at_warns("pale", qrcode_check_style(_code, _s), QRCodeWarning.LowContrast);
    _s.dark = c_black; _s.dark_end = c_yellow;
    at_warns("pale end of the gradient", qrcode_check_style(_code, _s), QRCodeWarning.LowContrast);
    _s.dark_end = undefined; _s.finder = c_ltgray;
    at_warns("pale corners", qrcode_check_style(_code, _s), QRCodeWarning.LowContrast);
    _s.finder = undefined; _s.dark = c_white; _s.light = c_black;
    at_warns("inverted", qrcode_check_style(_code, _s), QRCodeWarning.Inverted);
    _s = new QRCodeStyle(); _s.light_alpha = 0;
    at_warns("transparent", qrcode_check_style(_code, _s), QRCodeWarning.Transparent);
    _s = new QRCodeStyle(); _s.shape = QRCodeShape.Dot; _s.module_scale = 0.5;
    at_warns("small dots", qrcode_check_style(_code, _s), QRCodeWarning.SmallModules);
    _s = new QRCodeStyle(); _s.quiet_zone = 1;
    at_warns("quiet zone", qrcode_check_style(_code, _s), QRCodeWarning.QuietZone);
    at_warns("few pixels", qrcode_check_style(_code, new QRCodeStyle(), 80), QRCodeWarning.TooFewPixels);
    _s = new QRCodeStyle(); _s.logo = spr_qrcode_logo; _s.logo_scale = 0.5;
    at_warns("large logo", qrcode_check_style(_code, _s), QRCodeWarning.LogoTooLarge);
    _s.logo_scale = 0.9;
    at_warns("logo on the corners", qrcode_check_style(_code, _s), QRCodeWarning.LogoOverPatterns);
    var _scale = qrcode_get_logo_scale(_code, _s);
    _s.logo_scale = _scale;
    _check = qrcode_check_style(_code, _s);
    at_check("the safe logo is safe", _scale >= 0.15 && _check.ok && _check.damage > 0 && _check.damage <= 0.5, string(_scale) + " " + json_stringify(_check));
    at_fails("check: no code", qrcode_check_style(undefined, _s), QRCodeError.InvalidArgument);
    at_fails("check: no style", qrcode_check_style(_code, {}), QRCodeError.InvalidArgument);
    at_fails("surface: no code", qrcode_create_surface(undefined), QRCodeError.InvalidArgument);
    at_fails("sprite: module size", qrcode_create_sprite(_code, 0), QRCodeError.InvalidArgument);
    at_fails("surface: far too large", qrcode_create_surface(_code, 1000), QRCodeError.InvalidArgument);
    at_fails("buffer: no code", qrcode_create_buffer("a"), QRCodeError.InvalidArgument);
    at_equal("fit size", qrcode_get_fit_size(qrcode_create("HELLO"), 100), 87);
    at_equal("fit size: no room", qrcode_get_fit_size(qrcode_create("HELLO"), 20), 20);
}

/// Saves a surface for tools/check_pictures.py. _what says what is in it: { text }, { bytes } (base64), { texts }...
function at_save(_surface, _name, _what)
{
    _what.name = _name;
    _what.width = surface_get_width(_surface);
    _what.height = surface_get_height(_surface);
    if (at_web())
    {
        var _b = at_surface_buffer(_surface);
        _what.file = "gmqrcode_autotest_" + _name + ".rgba.b64";
        at_post(_what.file, buffer_base64_encode(_b, 0, buffer_get_size(_b)));
        buffer_delete(_b);
    }
    else
    {
        _what.file = "gmqrcode_autotest_" + _name + ".png";
        surface_save(_surface, _what.file);
    }
    array_push(global.at.pictures, json_stringify(_what));
}

function at_picture(_name, _code, _module, _style, _what)
{
    var _s = qrcode_create_surface(_code, _module, _style);
    at_check("picture " + _name, _s != undefined, qrcode_last_error());
    if (_s == undefined) return;
    at_save(_s, _name, _what);
    surface_free(_s);
}

function at_pictures()
{
    var _link = "https://play.example/join?room=K7QX", _o, _s, _code, _b, _text;
    // sizes
    var _versions = [1, 2, 5, 7, 14, 25, 40];
    for (var _i = 0; _i < array_length(_versions); _i++)
    {
        _o = new QRCodeOptions(); _o.version_min = _versions[_i];
        _text = string_copy(string_repeat(_link + " ", 80), 1, qrcode_get_capacity(_versions[_i], QRCodeLevel.Medium, QRCodeMode.Bytes));
        at_picture("version" + string(_versions[_i]), qrcode_create(_text, _o), 3, undefined, { text: _text });
    }
    // what can be in them
    at_picture("kanji", qrcode_create("日本語の漢字と、かな 2026"), 4, undefined, { text: "日本語の漢字と、かな 2026" });
    at_picture("utf8", qrcode_create("ñandú über 🎮 Привет 你好"), 4, undefined, { text: "ñandú über 🎮 Привет 你好" });
    _o = new QRCodeOptions(); _o.eci = true;
    at_picture("eci", qrcode_create("ñandú über 🎮", _o), 4, undefined, { text: "ñandú über 🎮" });
    _b = buffer_create(256, buffer_fixed, 1);
    for (var _i = 0; _i < 256; _i++) buffer_write(_b, buffer_u8, _i);
    at_picture("bytes", qrcode_create_bytes(_b), 4, undefined, { bytes: buffer_base64_encode(_b, 0, 256) });
    buffer_delete(_b);
    _text = qrcode_text_wifi("a;b,c", "x\\y:z\"w");
    at_picture("wifi", qrcode_create(_text), 4, undefined, { text: _text });
    var _c = new QRCodeContact(), _e = new QRCodeEvent();
    _c.first_name = "Ana"; _c.last_name = "Example"; _c.email = "ana@games.example";
    _text = qrcode_text_contact(_c);
    at_picture("contact", qrcode_create(_text), 4, undefined, { text: _text });
    _e.title = "Launch party"; _e.start_time = date_create_datetime(2027, 3, 20, 20, 0, 0);
    _text = qrcode_text_event(_e);
    at_picture("event", qrcode_create(_text), 4, undefined, { text: _text });
    // Micro QR
    _o = new QRCodeOptions(); _o.micro = QRCodeMicro.Only; _o.level = QRCodeLevel.None;
    at_picture("micro1", qrcode_create("12345", _o), 6, undefined, { text: "12345", micro: true });
    _o.level = QRCodeLevel.Low;
    at_picture("micro2", qrcode_create("ABC123", _o), 6, undefined, { text: "ABC123", micro: true });
    at_picture("micro3", qrcode_create("k7qx-ab", _o), 6, undefined, { text: "k7qx-ab", micro: true });
    at_picture("micro4", qrcode_create("play.example/ab", _o), 6, undefined, { text: "play.example/ab", micro: true });
    // several codes
    var _long = "";
    for (var _i = 1; _i <= 12; _i++) _long += "Line " + string(_i) + " of a level that a player made. ";
    var _l = qrcode_create_split(_long, undefined, 4);
    for (var _i = 0; _i < 4; _i++) at_picture("split" + string(_i), _l[_i], 4, undefined, { whole: _long, index: _i, count: 4 });

    // styles, plain and with the largest logo that qrcode_get_logo_scale allows
    _o = new QRCodeOptions(); _o.level = QRCodeLevel.High;
    _code = qrcode_create(_link, _o);
    var _shapes = [["square", 0, 1], ["square70", 0, 0.7], ["rounded", 1, 1], ["roundedhalf", 1, 0.5], ["dot", 2, 1], ["dot80", 2, 0.8], ["dot60", 2, 0.6]];
    for (var _i = 0; _i < array_length(_shapes); _i++)
        for (var _f = 0; _f <= 1; _f += 0.5)
        {
            _s = new QRCodeStyle();
            _s.shape = _shapes[_i][1];
            _s.finder_roundness = _f;
            if (_s.shape == QRCodeShape.Rounded) _s.roundness = _shapes[_i][2]; else _s.module_scale = _shapes[_i][2];
            _s.dark = make_colour_rgb(20, 30, 90);
            _s.dark_end = make_colour_rgb(150, 20, 110);
            at_check("no warning " + _shapes[_i][0], qrcode_check_style(_code, _s).ok);
            at_picture(_shapes[_i][0] + "_finder" + string(_f * 10), _code, 8, _s, { text: _link });
            _s.logo = spr_qrcode_logo;
            _s.logo_scale = qrcode_get_logo_scale(_code, _s);
            at_check("no warning with logo " + _shapes[_i][0], qrcode_check_style(_code, _s).ok);
            at_picture(_shapes[_i][0] + "_finder" + string(_f * 10) + "_logo", _code, 8, _s, { text: _link });
        }
    // the logo just under what can be repaired: if the count is right, every one of these is still read
    for (var _level = 0; _level <= 3; _level++)
        for (var _v = 1; _v <= 13; _v += 4)
        {
            _o = new QRCodeOptions(); _o.level = _level; _o.boost_level = false; _o.version_min = _v;
            _text = string_copy(string_repeat(_link + " ", 20), 1, qrcode_get_capacity(_v, _level, QRCodeMode.Bytes));
            _code = qrcode_create(_text, _o);
            _s = new QRCodeStyle(); _s.logo = spr_qrcode_logo;
            _s.logo_scale = qrcode_get_logo_scale(_code, _s, 0.9999);
            if (_s.logo_scale > 0) at_picture("limit_" + string(_v) + "_" + string(_level), _code, 6, _s, { text: _text, damage: qrcode_check_style(_code, _s).damage });
        }
    // colours that get a warning, to see what the decoders make of them
    _code = qrcode_create(_link);
    _s = new QRCodeStyle(); _s.dark = c_white; _s.light = c_black;
    at_picture("inverted", _code, 6, _s, { text: _link, optional: true });
    _s = new QRCodeStyle(); _s.dark = make_colour_rgb(170, 170, 170);
    at_picture("contrast33", _code, 6, _s, { text: _link, optional: true });
    // made without the graphics card
    _b = qrcode_create_buffer(_code, 5);
    var _side = qrcode_get_width(_code, 5), _surface = surface_create(_side, _side);
    buffer_set_surface(_b, _surface, 0);
    at_save(_surface, "from_buffer", { text: _link });
    surface_free(_surface);
    buffer_delete(_b);
}

/// Straight to the screen in a Draw event, at sizes and places that are not whole, half transparent, and turned
function at_direct()
{
    global.at.draw = function()
    {
        static _sizes = [250.5, 181.3, 333, 140, 210.7, 97];
        var _texts = [], _x = 10.4, _style = undefined;
        draw_clear(make_colour_rgb(60, 90, 70));
        for (var _i = 0; _i < 6; _i++)
        {
            array_push(_texts, "https://play.example/direct/" + string(_i));
            _style = new QRCodeStyle();
            _style.shape = _i mod 3;
            at_check("direct " + string(_i), qrcode_draw(qrcode_create(_texts[_i]), _x, 20.6 + _i * 13, _sizes[_i], _style), qrcode_last_error());
            _x += _sizes[_i] + 7.3;
        }
        draw_set_colour(c_white);
        draw_rectangle(20, 420, 260, 660, false);
        draw_set_alpha(0.7);
        qrcode_draw(qrcode_create("alpha"), 30, 430, 220);
        at_check("alpha stays", abs(draw_get_alpha() - 0.7) < 0.01);
        draw_set_alpha(1);
        at_check("no shader stays on", shader_current() == -1);
        matrix_set(matrix_world, matrix_build(500, 540, 0, 0, 0, 12, 1.3, 1.3, 1));
        _style.shape = QRCodeShape.Rounded;
        qrcode_draw(qrcode_create("turned"), -90, -90, 180, _style);
        matrix_set(matrix_world, matrix_build_identity());
        at_check("drawing nothing", !qrcode_draw(undefined, 0, 0, 100));
        array_push(_texts, "alpha", "turned");
        at_save(application_surface, "direct", { texts: _texts });
    };
}

// ---------------------------------------------------------------------------------------------------------------------
// rooms
// ---------------------------------------------------------------------------------------------------------------------

function at_room(_i)
{
    room_goto(global.at.rooms[_i]);
    global.at.wait = 12;
}

function at_screen(_i)
{
    at_check("room " + string(_i), room == global.at.rooms[_i]);
    if (!at_web()) screen_save("gmqrcode_autotest_room" + string(_i) + ".png");
}
