// GMQRCode_text: the texts that phones understand when they scan a code: links, Wi-Fi networks, contacts, calendar events, e-mails...
// Each function returns a string for qrcode_create, with the special characters of its format escaped. Needs no other script.
//
//   code = qrcode_create(qrcode_text_link("https://example.com/join", [["room", room_name], ["team", 2]]));
//   code = qrcode_create(qrcode_text_wifi("Arcade", "pass;word"));

enum QRCodeWifi
{
    Open = 0,   // no password
    Wpa = 1,    // WPA, WPA2, and networks that take both WPA2 and WPA3
    Wep = 2,    // old networks
    Sae = 3     // WPA3 only
}

/// @desc A person or a company, for qrcode_text_contact. Fields left empty are not written.
function QRCodeContact() constructor
{
    first_name = "";
    last_name = "";
    organization = "";
    job_title = "";
    mobile = "";            // phone numbers: +34 600 123 456
    phone = "";             // a second one, for work
    email = "";
    link = "";              // a web page
    street = "";
    city = "";
    region = "";            // state or province
    postcode = "";
    country = "";
    note = "";
}

/// @desc A calendar event, for qrcode_text_event.
function QRCodeEvent() constructor
{
    title = "";
    start_time = undefined; // a GameMaker datetime (date_create_datetime, date_current_datetime)
    end_time = undefined;   // the same; leave it out for an event without a length
    all_day = false;        // only the dates count. The end is the last day, included
    local_time = false;     // true: the hours are the same everywhere (doors open at 20:00), whatever the time zone of the phone
    place = "";
    description = "";
    link = "";
}

// ---------------------------------------------------------------------------------------------------------------------
// Links
// ---------------------------------------------------------------------------------------------------------------------

/// @desc A link with parameters: joins them with ? and &, and writes spaces, accents and symbols as %XX.
/// @param {String} _address The address: https://example.com/join. Written as it is, only spaces and characters outside ASCII are escaped
/// @param {Array<Array>} _parameters Pairs of name and value, [["room", "K7QX"], ["team", 2]], or a struct (its order is not kept)
/// @returns {String}
function qrcode_text_link(_address, _parameters = [])
{
    var _out = __qrcode_percent(_address, "!#$%&'()*+,/:;=?@[]-._~"), _tail = "", _hash = string_pos("#", _out);
    if (_hash > 0) { _tail = string_delete(_out, 1, _hash - 1); _out = string_copy(_out, 1, _hash - 1); }
    if (is_struct(_parameters))
    {
        var _names = variable_struct_get_names(_parameters), _pairs = [];
        for (var _i = 0; _i < array_length(_names); _i++) array_push(_pairs, [_names[_i], variable_struct_get(_parameters, _names[_i])]);
        _parameters = _pairs;
    }
    var _first = string_pos("?", _out) == 0, _end = string_copy(_out, string_length(_out), 1);
    for (var _i = 0; _i < array_length(_parameters); _i++)
    {
        if (_first) _out += "?"; else if (_i > 0 || (_end != "?" && _end != "&")) _out += "&";
        _first = false;
        _out += qrcode_text_escape_link(_parameters[_i][0]) + "=" + qrcode_text_escape_link(_parameters[_i][1]);
    }
    return _out + _tail;
}

/// @desc Escapes a value to put it in a link: everything except letters, digits and - . _ ~ becomes %XX.
/// @param {Any} _value A string, or anything string() takes
/// @returns {String}
function qrcode_text_escape_link(_value)
{
    return __qrcode_percent(string(_value), "-._~");
}

// ---------------------------------------------------------------------------------------------------------------------
// Wi-Fi
// ---------------------------------------------------------------------------------------------------------------------

/// @desc A Wi-Fi network: the phone offers to join it.
/// @param {String} _name The network's name (SSID), exactly as it is
/// @param {String} _password Its password. Leave it empty in open networks
/// @param {Enum.QRCodeWifi} _security How it is protected
/// @param {Bool} _hidden true when the network does not show its name
/// @returns {String}
function qrcode_text_wifi(_name, _password = "", _security = QRCodeWifi.Wpa, _hidden = false)
{
    if (_password == "") _security = QRCodeWifi.Open;
    var _type = "nopass";
    switch (_security)
    {
        case QRCodeWifi.Wpa: _type = "WPA"; break;
        case QRCodeWifi.Wep: _type = "WEP"; break;
        case QRCodeWifi.Sae: _type = "SAE"; break;
    }
    var _out = "WIFI:T:" + _type + ";S:" + __qrcode_backslash(_name, "\\;,\":") + ";";
    if (_security != QRCodeWifi.Open) _out += "P:" + __qrcode_backslash(_password, "\\;,\":") + ";";
    if (_hidden) _out += "H:true;";
    return _out + ";";
}

// ---------------------------------------------------------------------------------------------------------------------
// People
// ---------------------------------------------------------------------------------------------------------------------

/// @desc A contact card: the phone offers to save it. Written as vCard 3.0, or as the shorter MeCard, which has no job title, only one
/// address line and is read by fewer phones.
/// @param {Struct.QRCodeContact} _contact The contact
/// @param {Bool} _short true for MeCard
/// @returns {String}
function qrcode_text_contact(_contact, _short = false)
{
    var _c = _contact, _out, _full = string_trim(_c.first_name + " " + _c.last_name);
    if (_full == "") _full = _c.organization;
    if (_short)
    {
        var _me = "\\;:,\"";
        _out = "MECARD:N:" + (_c.last_name == "" ? __qrcode_backslash(_full, _me) : __qrcode_backslash(_c.last_name, _me) + (_c.first_name == "" ? "" : "," + __qrcode_backslash(_c.first_name, _me))) + ";";
        if (_c.organization != "") _out += "ORG:" + __qrcode_backslash(_c.organization, _me) + ";";
        if (_c.mobile != "") _out += "TEL:" + __qrcode_phone(_c.mobile) + ";";
        if (_c.phone != "") _out += "TEL:" + __qrcode_phone(_c.phone) + ";";
        if (_c.email != "") _out += "EMAIL:" + __qrcode_backslash(_c.email, _me) + ";";
        if (_c.link != "") _out += "URL:" + __qrcode_backslash(_c.link, _me) + ";";
        var _where = "", _parts = [_c.street, _c.city, _c.region, _c.postcode, _c.country];
        for (var _i = 0; _i < 5; _i++) if (_parts[_i] != "") _where += (_where == "" ? "" : " ") + _parts[_i];
        if (_where != "") _out += "ADR:" + __qrcode_backslash(_where, _me) + ";";
        if (_c.note != "") _out += "NOTE:" + __qrcode_backslash(_c.note, _me) + ";";
        return _out + ";";
    }
    var _n = "\r\n";
    _out = "BEGIN:VCARD" + _n + "VERSION:3.0" + _n;
    _out += "N:" + __qrcode_ical(_c.last_name) + ";" + __qrcode_ical(_c.first_name) + ";;;" + _n + "FN:" + __qrcode_ical(_full) + _n;
    if (_c.organization != "") _out += "ORG:" + __qrcode_ical(_c.organization) + _n;
    if (_c.job_title != "") _out += "TITLE:" + __qrcode_ical(_c.job_title) + _n;
    if (_c.mobile != "") _out += "TEL;TYPE=CELL:" + __qrcode_phone(_c.mobile) + _n;
    if (_c.phone != "") _out += "TEL;TYPE=WORK:" + __qrcode_phone(_c.phone) + _n;
    if (_c.email != "") _out += "EMAIL:" + __qrcode_ical(_c.email) + _n;
    if (_c.link != "") _out += "URL:" + __qrcode_line(_c.link) + _n;
    if (_c.street + _c.city + _c.region + _c.postcode + _c.country != "")
        _out += "ADR:;;" + __qrcode_ical(_c.street) + ";" + __qrcode_ical(_c.city) + ";" + __qrcode_ical(_c.region) + ";" + __qrcode_ical(_c.postcode) + ";" + __qrcode_ical(_c.country) + _n;
    if (_c.note != "") _out += "NOTE:" + __qrcode_ical(_c.note) + _n;
    return _out + "END:VCARD";
}

/// @desc A phone number: the phone offers to call it.
/// @param {String} _number +34 600 123 456: with + and the country it works everywhere
/// @returns {String}
function qrcode_text_phone(_number) { return "tel:" + __qrcode_phone(_number); }

/// @desc A text message, ready to send.
/// @param {String} _number The number it goes to
/// @param {String} _message The text
/// @returns {String}
function qrcode_text_sms(_number, _message = "") { return "SMSTO:" + __qrcode_phone(_number) + (_message == "" ? "" : ":" + _message); }

/// @desc An e-mail, ready to send.
/// @param {String} _address The address it goes to
/// @param {String} _subject Its subject
/// @param {String} _body Its text
/// @returns {String}
function qrcode_text_email(_address, _subject = "", _body = "")
{
    var _out = "mailto:" + __qrcode_percent(_address, "-._~@+,");
    if (_subject != "") _out += "?subject=" + qrcode_text_escape_link(_subject);
    if (_body != "") _out += (_subject == "" ? "?" : "&") + "body=" + qrcode_text_escape_link(string_replace_all(string_replace_all(_body, "\r", ""), "\n", "\r\n"));
    return _out;
}

/// @desc A place on the map.
/// @param {Real} _latitude Degrees, north is positive
/// @param {Real} _longitude Degrees, east is positive
/// @returns {String}
function qrcode_text_location(_latitude, _longitude) { return "geo:" + __qrcode_degrees(_latitude) + "," + __qrcode_degrees(_longitude); }

// ---------------------------------------------------------------------------------------------------------------------
// Events
// ---------------------------------------------------------------------------------------------------------------------

/// @desc A calendar event (iCalendar): the phone offers to add it. The hours are written in UTC, so a phone in another time zone shows its
/// own hour.
/// @param {Struct.QRCodeEvent} _event The event. Without a start_time the result is an empty string
/// @returns {String}
function qrcode_text_event(_event)
{
    var _e = _event, _n = "\r\n";
    if (_e.start_time == undefined) return "";
    var _out = "BEGIN:VCALENDAR" + _n + "VERSION:2.0" + _n + "BEGIN:VEVENT" + _n + "SUMMARY:" + __qrcode_ical(_e.title) + _n;
    if (_e.all_day)
    {
        // the day in the file is the first one that is not in the event any more
        var _last = _e.end_time == undefined ? _e.start_time : _e.end_time;
        _out += "DTSTART;VALUE=DATE:" + __qrcode_time(_e.start_time, false, true) + _n + "DTEND;VALUE=DATE:" + __qrcode_time(date_inc_day(_last, 1), false, true) + _n;
    }
    else
    {
        _out += "DTSTART:" + __qrcode_time(_e.start_time, !_e.local_time, false) + _n;
        if (_e.end_time != undefined) _out += "DTEND:" + __qrcode_time(_e.end_time, !_e.local_time, false) + _n;
    }
    if (_e.place != "") _out += "LOCATION:" + __qrcode_ical(_e.place) + _n;
    if (_e.description != "") _out += "DESCRIPTION:" + __qrcode_ical(_e.description) + _n;
    if (_e.link != "") _out += "URL:" + __qrcode_line(_e.link) + _n;
    return _out + "END:VEVENT" + _n + "END:VCALENDAR";
}

// ---------------------------------------------------------------------------------------------------------------------
// Internal
// ---------------------------------------------------------------------------------------------------------------------

/// %XX for every byte of the text that is not a letter, a digit or in _keep
function __qrcode_percent(_text, _keep)
{
    static _hex = "0123456789ABCDEF";
    var _bytes = __qrcode_text_utf8(string(_text)), _out = "";
    for (var _i = 0; _i < array_length(_bytes); _i++)
    {
        var _c = _bytes[_i];
        if ((_c >= 48 && _c <= 57) || (_c >= 65 && _c <= 90) || (_c >= 97 && _c <= 122) || (_c > 32 && _c < 127 && string_pos(chr(_c), _keep) > 0)) _out += chr(_c);
        else _out += "%" + string_char_at(_hex, _c div 16 + 1) + string_char_at(_hex, _c mod 16 + 1);
    }
    return _out;
}

/// The bytes of a text in UTF-8. HTML5 writes an emoji as two halves of three bytes (surrogates), which no reader understands: they are
/// joined here into the four bytes it should have
function __qrcode_text_utf8(_text)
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

/// A backslash before each character of _special
function __qrcode_backslash(_text, _special)
{
    var _out = "";
    _text = string(_text);
    for (var _i = 1; _i <= string_length(_text); _i++)
    {
        var _c = string_char_at(_text, _i);
        if (string_pos(_c, _special) > 0) _out += "\\";
        _out += _c;
    }
    return _out;
}

/// Text of a vCard or iCalendar field
function __qrcode_ical(_text)
{
    _text = string_replace_all(string_replace_all(string(_text), "\r\n", "\n"), "\r", "\n");
    return string_replace_all(__qrcode_backslash(_text, "\\;,"), "\n", "\\n");
}

/// A link inside one: no escaping, but it can't start another line
function __qrcode_line(_text)
{
    return string_replace_all(string_replace_all(string(_text), "\r", ""), "\n", "");
}

/// Digits, + * # and nothing else
function __qrcode_phone(_number)
{
    var _out = "";
    _number = string(_number);
    for (var _i = 1; _i <= string_length(_number); _i++)
    {
        var _c = string_char_at(_number, _i);
        if (string_pos(_c, "0123456789*#") > 0 || (_c == "+" && _out == "")) _out += _c;
    }
    return _out;
}

function __qrcode_degrees(_value)
{
    var _s = string_format(abs(_value), 1, 6);
    while (string_char_at(_s, string_length(_s)) == "0" && string_char_at(_s, string_length(_s) - 1) != ".") _s = string_copy(_s, 1, string_length(_s) - 1);
    return (_value < 0 ? "-" : "") + _s;
}

/// 20261231T235900, with a Z when it is UTC
function __qrcode_time(_time, _utc, _only_date)
{
    var _zone = date_get_timezone();
    if (_utc) date_set_timezone(timezone_utc);
    var _two = function(_n) { return (_n < 10 ? "0" : "") + string(floor(_n)); };
    var _out = string(floor(date_get_year(_time))) + _two(date_get_month(_time)) + _two(date_get_day(_time));
    if (!_only_date) _out += "T" + _two(date_get_hour(_time)) + _two(date_get_minute(_time)) + _two(date_get_second(_time)) + (_utc ? "Z" : "");
    if (_utc) date_set_timezone(_zone);
    return _out;
}
