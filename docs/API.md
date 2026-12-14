# GMQRCode API

Written by `tools/make_api_docs.py` from the comments in the scripts; edit those, not this file.

## GMQRCode

The encoder. Needs nothing else.

### enum QRCodeLevel

| Member | Value | |
|---|---|---|
| None | -1 | only the smallest Micro QR code (M1): mistakes are noticed, not repaired |
| Low | 0 | about 7% of the code |
| Medium | 1 | about 15% |
| Quartile | 2 | about 25% |
| High | 3 | about 30%: for logos and codes that get dirty |

### enum QRCodeMode

| Member | Value | |
|---|---|---|
| Numeric | 0 | 0-9, 3.3 bits each |
| Alphanumeric | 1 | 0-9 A-Z space $ % * + - . / :, 5.5 bits each |
| Bytes | 2 | anything, 8 bits per byte |
| Kanji | 3 | Japanese characters of Shift JIS, 13 bits each instead of 24. Needs GMQRCode_kanji |
| Eci | 4 | not data: names the text encoding of what follows |

### enum QRCodeMicro

| Member | Value | |
|---|---|---|
| Never | 0 |  |
| Prefer | 1 | a Micro QR code when the data fits, a normal one when not |
| Only | 2 |  |

### enum QRCodeError

| Member | Value | |
|---|---|---|
| Ok | 0 |  |
| InvalidArgument | -1 | a value out of range, or not a code / text / buffer |
| TooLong | -2 | the data does not fit the largest version allowed |
| Unsupported | -3 | this mode or option does not exist in the kind of code asked for |
| TooManyCodes | -4 | qrcode_create_split would need more than 16 codes |
| DrawFailed | -5 | no surface or sprite could be made |

### struct QRCodeOptions

`new QRCodeOptions()`

Options of qrcode_create and its relatives. Change the fields you need.

| Field | Starts as | |
|---|---|---|
| level | `QRCodeLevel.Medium` | the least error correction you accept |
| boost_level | `true` | use a higher level when it costs no extra size |
| version_min | `1` | 1 (21x21 modules) to 40 (177x177). The smallest version that fits is used |
| version_max | `40` | fewer modules are easier to scan: limit it when the code is drawn small |
| mask | `-1` | 0 to 7 (Micro QR: 0 to 3) forces a mask pattern; -1 picks the best |
| micro | `QRCodeMicro.Never` | a QRCodeMicro value |
| eci | `false` | true: state that the text is UTF-8. Correct, but some old readers show garbage |
| kanji | `true` | use Kanji mode where it saves room (needs the script GMQRCode_kanji) |

### struct QRCode

`new QRCode(geometry, level, mask)`

A finished code, made by the qrcode_create functions. Read its fields, don't change them.

| Field | Starts as | |
|---|---|---|
| version | `geometry.version` | 1 to 40, or 1 to 4 for a Micro QR code (M1 to M4) |
| micro | `geometry.micro` | true for a Micro QR code |
| size | `geometry.size` | modules per side, without the quiet zone |
| level | `level` | the QRCodeLevel it got, which may be higher than the one asked for |
| mask | `mask` | the mask pattern used |
| bits_used | `0` | bits of data, out of bits_capacity |
| bits_capacity | `0` | what this version and level can hold |
| segments | `[]` | how the data was written: an array of { mode, count } |
| sequence_index | `0` | codes of qrcode_create_split: this one's place, from 0 |
| sequence_count | `1` | and how many there are |

### qrcode_create

`qrcode_create(text, options = undefined)`

Encodes a text in the smallest code it fits in.

- `text` (String) The text: a link, or one made by the qrcode_text_* functions
- `options` (Struct.QRCodeOptions) Leave it out for the defaults

Returns `Struct.QRCode` The code, or undefined (see qrcode_last_error)

### qrcode_create_bytes

`qrcode_create_bytes(buffer, offset = 0, count = -1, options = undefined)`

Encodes the bytes of a buffer. Readers show bytes that are not UTF-8 text in different ways; a game that reads the code itself gets them back exactly.

- `buffer` (Id.Buffer) Any buffer; it is only read
- `offset` (Real) First byte
- `count` (Real) How many bytes (up to 2953), or -1 for the rest of the buffer
- `options` (Struct.QRCodeOptions) Leave it out for the defaults

Returns `Struct.QRCode` The code, or undefined (see qrcode_last_error)

### qrcode_create_segments

`qrcode_create_segments(segments, options = undefined)`

Encodes segments you chose yourself, in order. Only needed to control the modes: qrcode_create already finds the best mix.

- `segments` (Array<Struct>) Made with qrcode_segment, qrcode_segment_bytes and qrcode_segment_eci
- `options` (Struct.QRCodeOptions) Leave it out for the defaults

Returns `Struct.QRCode` The code, or undefined (see qrcode_last_error)

### qrcode_create_split

`qrcode_create_split(text, options = undefined, codes = 0)`

Splits a long text over several codes (Structured Append, up to 16). Scanner apps and libraries that know it put the text back together in any order; the cameras of most phones do not, and show one piece at a time. A text that fits one code gives one normal code.

- `text` (String) The text
- `options` (Struct.QRCodeOptions) version_max sets how large each code may be. Leave it out for the defaults
- `codes` (Real) How many codes to make (2 to 16), or 0 for as few as possible

Returns `Array<Struct.QRCode>` The codes, all of the same size, or undefined (see qrcode_last_error)

### qrcode_create_split_bytes

`qrcode_create_split_bytes(buffer, offset = 0, count = -1, options = undefined, codes = 0)`

qrcode_create_split for the bytes of a buffer.

- `buffer` (Id.Buffer) Any buffer; it is only read
- `offset` (Real) First byte
- `count` (Real) How many bytes, or -1 for the rest of the buffer
- `options` (Struct.QRCodeOptions) version_max sets how large each code may be. Leave it out for the defaults
- `codes` (Real) How many codes to make (2 to 16), or 0 for as few as possible

Returns `Array<Struct.QRCode>` The codes, or undefined (see qrcode_last_error)

### qrcode_segment

`qrcode_segment(mode, text)`

A stretch of text in one mode, for qrcode_create_segments.

- `mode` (Enum.QRCodeMode) Numeric, Alphanumeric, Bytes (as UTF-8) or Kanji
- `text` (String) The text: every character must exist in that mode

Returns `Struct` The segment, or undefined (see qrcode_last_error)

### qrcode_segment_bytes

`qrcode_segment_bytes(buffer, offset = 0, count = -1)`

A stretch of raw bytes, for qrcode_create_segments.

- `buffer` (Id.Buffer) Any buffer; it is only read
- `offset` (Real) First byte
- `count` (Real) How many bytes, or -1 for the rest of the buffer

Returns `Struct` The segment, or undefined (see qrcode_last_error)

### qrcode_segment_eci

`qrcode_segment_eci(number = 26)`

States the text encoding of the segments after it (an Extended Channel Interpretation), for qrcode_create_segments.

- `number` (Real) The ECI number: 26 is UTF-8, 20 Shift JIS, 3 ISO 8859-1

Returns `Struct` The segment, or undefined (see qrcode_last_error)

### qrcode_get_module

`qrcode_get_module(code, x, y)`

Whether a module (one small square of the code) is dark. Outside the code everything is light.

- `code` (Struct.QRCode) The code
- `x` (Real) Column, from 0 at the left
- `y` (Real) Row, from 0 at the top

Returns `Bool` true when dark

### qrcode_create_module_buffer

`qrcode_create_module_buffer(code)`

The modules as a new buffer of size * size bytes, row by row: 1 dark, 0 light. Delete it with buffer_delete.

- `code` (Struct.QRCode) The code

Returns `Id.Buffer` The buffer, or undefined when the first argument is not a code

### qrcode_to_text

`qrcode_to_text(code, dark = "##", light = "  ")`

The code drawn with text characters, for the console of a game server or a log. Use two characters per module, so that it comes out square.

- `code` (Struct.QRCode) The code
- `dark` (String) A dark module. The defaults suit dark text on a light background: swap the two on a dark console
- `light` (String) A light module

Returns `String` Lines ending in a line break, with the quiet zone around the code

### qrcode_get_quiet_zone

`qrcode_get_quiet_zone(code)`

The empty border a code needs, in modules: 4, or 2 for a Micro QR code.

- `code` (Struct.QRCode) The code

Returns `Real`

### qrcode_get_capacity

`qrcode_get_capacity(version, level, mode, micro = false)`

How many characters fit in a version, in one mode (how many bytes, for Bytes).

- `version` (Real) 1 to 40, or 1 to 4 for Micro QR
- `level` (Enum.QRCodeLevel) The error correction level
- `mode` (Enum.QRCodeMode) Numeric, Alphanumeric, Bytes or Kanji
- `micro` (Bool) true for Micro QR

Returns `Real` The number of characters, 0 when that combination does not exist

### qrcode_is_code

`qrcode_is_code(code)`

Whether a value is a code made by this library.

- `code` (Any) Anything

Returns `Bool`

### qrcode_last_error

`qrcode_last_error() { return _qrcode_state()`

Why the last call that failed did, in words. Empty when none has.

Returns `String`

### qrcode_last_error_code

`qrcode_last_error_code() { return _qrcode_state()`

Why the last call that failed did, as a QRCodeError. A call that works does not clear it.

Returns `Enum.QRCodeError`

### qrcode_get_version

`qrcode_get_version()`

The library's version.

Returns `String`

## GMQRCode_draw

Draws the codes. Needs GMQRCode and the shader `shd_qrcode`.

### enum QRCodeShape

| Member | Value | |
|---|---|---|
| Square | 0 |  |
| Rounded | 1 | neighbours melt together, free corners are round (QRCodeStyle.roundness) |
| Dot | 2 | each module is a dot (QRCodeStyle.module_scale) |

### enum QRCodeWarning

| Member | Value | |
|---|---|---|
| LowContrast | 1 | the dark and light colours are too close |
| Inverted | 2 | light modules on a dark background: many readers do not see them |
| Transparent | 3 | no background: the game must put a light one behind the code |
| SmallModules | 4 | QRCodeStyle.module_scale is so small that the code fades |
| QuietZone | 5 | less empty border than the standard asks for |
| LogoTooLarge | 6 | the logo hides more than half of what error correction can repair |
| LogoOverPatterns | 7 | the logo covers a finder pattern or the format information |
| TooFewPixels | 8 | fewer than 3 pixels per module |

### struct QRCodeStyle

`new QRCodeStyle()`

How a code looks. Change the fields you need; one style can serve many codes.

| Field | Starts as | |
|---|---|---|
| dark | `c_black` | colour of the modules |
| light | `c_white` | colour of the background and the quiet zone |
| light_alpha | `1` | 0: no background |
| dark_end | `undefined` | a colour: the modules go from dark to this one |
| gradient_angle | `315` | the way they go, in degrees: 0 right, 90 up, 315 down and to the right |
| finder | `undefined` | a colour for the three large corner squares |
| shape | `QRCodeShape.Square` | a QRCodeShape |
| roundness | `1` | Rounded: 0 square to 1 fully round |
| module_scale | `1` | Square and Dot: width of a module, 0.5 to 1 |
| finder_roundness | `0` | the corner squares: 0 square to 1 circles. Some simple readers only find square ones |
| quiet_zone | `-1` | empty border in modules; -1 for what the standard asks (4, Micro QR 2) |
| logo | `undefined` | a sprite for the middle |
| logo_image | `0` | its image |
| logo_scale | `0.2` | its longest side, as a part of the code's side |
| logo_margin | `0.5` | light room around it, in modules; it grows to whole modules |

### struct QRCodeCheck

`new QRCodeCheck()`

What qrcode_check_style found.

| Field | Starts as | |
|---|---|---|
| ok | `true` | no warnings |
| warnings | `[]` | an array of { kind (a QRCodeWarning), text } |
| contrast | `1` | between the dark and light colours, 0 to 1. Under 0.4 gives a warning |
| damage | `0` | what the logo hides, as a part of what error correction can repair. 1 or more: it can't be read |

### qrcode_draw

`qrcode_draw(code, x, y, size, style = undefined)`

Draws a code, in any Draw event. It follows draw_set_alpha. Any size works; whole pixels per module (qrcode_get_fit_size) look sharpest. The first time a code is drawn with a style that is hard to scan, the output window says why.

- `code` (Struct.QRCode) The code. undefined draws nothing
- `x` (Real) Left
- `y` (Real) Top
- `size` (Real) Width and height, quiet zone included
- `style` (Struct.QRCodeStyle) Leave it out for black squares on white

Returns `Bool` true when it was drawn

### qrcode_create_surface

`qrcode_create_surface(code, module_size = 8, style = undefined)`

Draws a code on a new surface. Surfaces can be lost at any time: check surface_exists and make it again, or use a sprite.

- `code` (Struct.QRCode) The code
- `module_size` (Real) Pixels per module, a whole number. 8 is a good start
- `style` (Struct.QRCodeStyle) Leave it out for black squares on white

Returns `Id.Surface` The surface, or undefined (see qrcode_last_error). Free it with surface_free

### qrcode_create_sprite

`qrcode_create_sprite(code, module_size = 8, style = undefined, xorigin = 0, yorigin = 0)`

Draws a code into a new sprite: the simplest way to show a code that does not change, or to save it (sprite_save).

- `code` (Struct.QRCode) The code
- `module_size` (Real) Pixels per module, a whole number. 8 is a good start
- `style` (Struct.QRCodeStyle) Leave it out for black squares on white
- `xorigin` (Real) Origin of the sprite
- `yorigin` (Real) Origin of the sprite

Returns `Asset.GMSprite` The sprite, or undefined (see qrcode_last_error). Delete it with sprite_delete

### qrcode_create_buffer

`qrcode_create_buffer(code, module_size = 1, style = undefined)`

The picture of a code as RGBA pixels in a new buffer, ready for buffer_set_surface or a PNG writer. It is made without the graphics card, so it works on a server and outside Draw events, but only knows the colours and the quiet zone of a style: no shapes, gradient or logo.

- `code` (Struct.QRCode) The code
- `module_size` (Real) Pixels per module, a whole number
- `style` (Struct.QRCodeStyle) Leave it out for black on white

Returns `Id.Buffer` The buffer, with qrcode_get_width pixels per side and 4 bytes per pixel, or undefined (see qrcode_last_error). Delete it with buffer_delete

### qrcode_get_width

`qrcode_get_width(code, module_size, style = undefined)`

Width and height of a picture of the code in pixels, quiet zone included.

- `code` (Struct.QRCode) The code
- `module_size` (Real) Pixels per module
- `style` (Struct.QRCodeStyle) Leave it out for the standard quiet zone

Returns `Real`

### qrcode_get_fit_size

`qrcode_get_fit_size(code, room, style = undefined)`

The largest size up to room with whole pixels per module, for qrcode_draw. Returns room itself when a module would get less than one pixel.

- `code` (Struct.QRCode) The code
- `room` (Real) Pixels there are
- `style` (Struct.QRCodeStyle) Leave it out for the standard quiet zone

Returns `Real`

### qrcode_draw_flush

`qrcode_draw_flush()`

Frees the small sprites kept for the codes drawn lately. The next qrcode_draw makes its own again. Only needed to get the last bit of memory back.

### qrcode_check_style

`qrcode_check_style(code, style, size = 0)`

Looks for what makes a style hard to scan. The colours are compared by brightness, as readers do. For the logo it counts, block by block, the codewords it hides against the ones error correction can repair, so it is exact for this code.

- `code` (Struct.QRCode) The code
- `style` (Struct.QRCodeStyle) The style
- `size` (Real) The size it is drawn at, in screen pixels, to check that too; 0 skips it

Returns `Struct.QRCodeCheck` What it found, or undefined (see qrcode_last_error)

### qrcode_get_logo_scale

`qrcode_get_logo_scale(code, style, damage = 0.5)`

The largest logo_scale that keeps enough error correction free.

- `code` (Struct.QRCode) The code
- `style` (Struct.QRCodeStyle) The style, with its logo and logo_margin set. It is not changed
- `damage` (Real) How much of the error correction the logo may use, 0 to 1

Returns `Real` The scale, 0 when not even a small logo fits

## GMQRCode_text

Writes the texts phones understand. Needs nothing else.

### enum QRCodeWifi

| Member | Value | |
|---|---|---|
| Open | 0 | no password |
| Wpa | 1 | WPA, WPA2, and networks that take both WPA2 and WPA3 |
| Wep | 2 | old networks |
| Sae | 3 | WPA3 only |

### struct QRCodeContact

`new QRCodeContact()`

A person or a company, for qrcode_text_contact. Fields left empty are not written.

| Field | Starts as | |
|---|---|---|
| first_name | `""` |  |
| last_name | `""` |  |
| organization | `""` |  |
| job_title | `""` |  |
| mobile | `""` | phone numbers: +34 600 123 456 |
| phone | `""` | a second one, for work |
| email | `""` |  |
| link | `""` | a web page |
| street | `""` |  |
| city | `""` |  |
| region | `""` | state or province |
| postcode | `""` |  |
| country | `""` |  |
| note | `""` |  |

### struct QRCodeEvent

`new QRCodeEvent()`

A calendar event, for qrcode_text_event.

| Field | Starts as | |
|---|---|---|
| title | `""` |  |
| start_time | `undefined` | a GameMaker datetime (date_create_datetime, date_current_datetime) |
| end_time | `undefined` | the same; leave it out for an event without a length |
| all_day | `false` | only the dates count. The end is the last day, included |
| local_time | `false` | true: the hours are the same everywhere (doors open at 20:00), whatever the time zone of the phone |
| place | `""` |  |
| description | `""` |  |
| link | `""` |  |

### qrcode_text_link

`qrcode_text_link(address, parameters = [])`

A link with parameters: joins them with ? and &, and writes spaces, accents and symbols as %XX.

- `address` (String) The address: https://example.com/join. Written as it is, only spaces and characters outside ASCII are escaped
- `parameters` (Array<Array>) Pairs of name and value, [["room", "K7QX"], ["team", 2]], or a struct (its order is not kept)

Returns `String`

### qrcode_text_escape_link

`qrcode_text_escape_link(value)`

Escapes a value to put it in a link: everything except letters, digits and - . _ ~ becomes %XX.

- `value` (Any) A string, or anything string() takes

Returns `String`

### qrcode_text_wifi

`qrcode_text_wifi(name, password = "", security = QRCodeWifi.Wpa, hidden = false)`

A Wi-Fi network: the phone offers to join it.

- `name` (String) The network's name (SSID), exactly as it is
- `password` (String) Its password. Leave it empty in open networks
- `security` (Enum.QRCodeWifi) How it is protected
- `hidden` (Bool) true when the network does not show its name

Returns `String`

### qrcode_text_contact

`qrcode_text_contact(contact, short = false)`

A contact card: the phone offers to save it. Written as vCard 3.0, or as the shorter MeCard, which has no job title, only one address line and is read by fewer phones.

- `contact` (Struct.QRCodeContact) The contact
- `short` (Bool) true for MeCard

Returns `String`

### qrcode_text_phone

`qrcode_text_phone(number) { return "tel:" + _qrcode_phone(number)`

A phone number: the phone offers to call it.

- `number` (String) +34 600 123 456: with + and the country it works everywhere

Returns `String`

### qrcode_text_sms

`qrcode_text_sms(number, message = "") { return "SMSTO:" + _qrcode_phone(number) + (message == "" ? "" : ":" + message)`

A text message, ready to send.

- `number` (String) The number it goes to
- `message` (String) The text

Returns `String`

### qrcode_text_email

`qrcode_text_email(address, subject = "", body = "")`

An e-mail, ready to send.

- `address` (String) The address it goes to
- `subject` (String) Its subject
- `body` (String) Its text

Returns `String`

### qrcode_text_location

`qrcode_text_location(latitude, longitude) { return "geo:" + _qrcode_degrees(latitude) + "," + _qrcode_degrees(longitude)`

A place on the map.

- `latitude` (Real) Degrees, north is positive
- `longitude` (Real) Degrees, east is positive

Returns `String`

### qrcode_text_event

`qrcode_text_event(event)`

A calendar event (iCalendar): the phone offers to add it. The hours are written in UTC, so a phone in another time zone shows its own hour.

- `event` (Struct.QRCodeEvent) The event. Without a start_time the result is an empty string

Returns `String`
