# GMQRCode guide

Recipes with code. Every function and field is in [API.md](API.md).

- [A join code](#a-join-code)
- [Codes that scan well](#codes-that-scan-well)
- [Colours, shapes and a logo](#colours-shapes-and-a-logo)
- [Wi-Fi, contacts, events and the rest](#wi-fi-contacts-events-and-the-rest)
- [Saving a picture](#saving-a-picture)
- [Long data: several codes](#long-data-several-codes)
- [Micro QR](#micro-qr)
- [Japanese text](#japanese-text)
- [Bytes](#bytes)
- [On a server](#on-a-server)
- [Speed](#speed)
- [HTML5](#html5)

## A join code

The player points a phone at the screen and lands in the room.

```gml
// Create
link = qrcode_text_link("https://play.example/join", [["room", room_code], ["name", host_name]]);
code = qrcode_create(link);
if (code == undefined) show_debug_message(qrcode_last_error());

// Draw GUI
var _size = qrcode_get_fit_size(code, 320);   // whole pixels per module: the sharpest
qrcode_draw(code, 40, 40, _size);
```

Make the code once, when the text changes, not in a Draw or Step event. Drawing it every frame is cheap.

`qrcode_text_link` escapes the values, so a name such as `Ana & Leo` does not break the link. Always write `https://` at the front:
without it many phones show the text and offer no link.

## Codes that scan well

- **Keep the text short.** Fewer characters make fewer, larger modules. `version_max` sets a limit: `qrcode_create` then fails
  instead of making a code that is too dense for the place it goes.
- **Leave the quiet zone alone.** The empty border is part of the code. `qrcode_draw` includes it in the size.
- **Dark on light.** Many readers don't see light modules on a dark background.
- **Capital letters and digits take less room.** `K7QX2M` takes 5.5 bits per character, `k7qx2m` takes 8. Addresses of web sites can be
  written in capitals up to the first `/` after the name.
- **At least 3 screen pixels per module**, more on a TV that is read from the sofa: the code should be about a tenth as wide as the
  distance it is read from.

`qrcode_check_style(code, style, size)` checks all of that but the first one.

## Colours, shapes and a logo

```gml
var _o = new QRCodeOptions();
_o.level = QRCodeLevel.High;             // the logo hides part of the code
code = qrcode_create(link, _o);

style = new QRCodeStyle();
style.shape = QRCodeShape.Rounded;
style.dark = make_colour_rgb(20, 30, 90);
style.dark_end = make_colour_rgb(150, 20, 110);   // a gradient
style.finder_roundness = 0.5;
style.logo = spr_logo;
style.logo_scale = qrcode_get_logo_scale(code, style);   // the largest safe one

var _check = qrcode_check_style(code, style, 320);
for (var _i = 0; _i < array_length(_check.warnings); _i++) show_debug_message(_check.warnings[_i].text);
```

| Warning | What it means | What to do |
|---|---|---|
| `LowContrast` | The colours differ by less than 40% in brightness. Hue does not count: red on green can be as good as invisible | Darker modules, lighter background |
| `Inverted` | Light modules on a dark background | Swap the colours, or put the code on a light card |
| `Transparent` | `light_alpha` is under 1 | Draw something light and even behind it |
| `SmallModules` | Dots or squares under 60% of their place | Raise `module_scale` |
| `QuietZone` | Less border than the standard asks for | `quiet_zone = -1` |
| `LogoTooLarge` | The logo hides over half of what error correction repairs. `damage` of 1 or more: it can't be read | `QRCodeLevel.High`, or a smaller `logo_scale` |
| `LogoOverPatterns` | The logo reaches the corners a reader looks for | A smaller `logo_scale` |
| `TooFewPixels` | Under 3 pixels per module | A larger size, a shorter text, or a lower level |

The damage is counted, not guessed: for this code and this logo, how many codewords of each block are hidden against how many that
block can repair. The other half is left for what happens outside the game: glare, dirt, a photo at an angle.

The first time a code is drawn with a style that gets a warning, the output window says so too.

**Round corner squares cost some readers.** In the tests zxing-cpp reads every shape. OpenCV's detector finds none of the codes whose
`finder_roundness` is 0.5 or 1, and all of those with square corners, whatever the shape of the modules. `qrcode_check_style` gives no warning for
this. Keep it at 0 when you don't know what will read the code.

## Wi-Fi, contacts, events and the rest

```gml
code = qrcode_create(qrcode_text_wifi("Arcade guests", "player;one"));   // special characters are escaped

var _c = new QRCodeContact();
_c.first_name = "Ana";
_c.organization = "Kaguva Games";
_c.email = "ana@games.example";
code = qrcode_create(qrcode_text_contact(_c));

var _e = new QRCodeEvent();
_e.title = "Launch party";
_e.start_time = date_create_datetime(2027, 3, 20, 20, 0, 0);
_e.end_time = date_inc_hour(_e.start_time, 3);
_e.place = "Main hall";
code = qrcode_create(qrcode_text_event(_e));
```

Also `qrcode_text_phone`, `_sms`, `_email` and `_location`.

- A code with a Wi-Fi password shows it to anyone who scans it.
- Dates follow the game's time zone setting (`date_set_timezone`) and are written in UTC. `local_time = true` keeps the hour the same
  everywhere.
- Contacts and events are long: expect a code of 40 to 60 modules. Leave out the fields you don't need.

## Saving a picture

```gml
var _sprite = qrcode_create_sprite(code, 12, style);   // 12 pixels per module
sprite_save(_sprite, 0, "invite.png");
sprite_delete(_sprite);
```

`qrcode_create_surface` gives a surface instead. `qrcode_create_buffer` gives RGBA pixels and needs no graphics card.

## Long data: several codes

```gml
var _o = new QRCodeOptions();
_o.version_max = 15;                          // how dense each code may be
codes = qrcode_create_split(level_data, _o);  // an array of up to 16 codes
```

This is the standard's Structured Append. **The cameras of most phones don't join the pieces**; they show each one alone. Use it when you
choose the reader: a scanner app, or your own game with a decoder that gives the sequence numbers. For anything a player scans with
the camera, upload the data and put a link in the code.

## Micro QR

```gml
_o.micro = QRCodeMicro.Prefer;   // a Micro QR code when the text fits
```

A single corner square and 11 to 17 modules: up to 35 digits or 15 characters. **Most phone cameras don't read them.** Use them for
your own scanner, or for paper with no room.

## Japanese text

With the script `GMQRCode_kanji` in the project, Japanese text takes 13 bits per character, not 24. It adds 20 KB to the game. It is used when
every character of the text outside ASCII is in its table; a text that mixes in an emoji or an accent is written as UTF-8 as a whole, because
readers guess the encoding of the whole text.

## Bytes

```gml
code = qrcode_create_bytes(buffer);   // up to 2953 bytes
```

Phones show bytes that are not text in different ways, so this is for readers of your own. Otherwise write the bytes as text first
(`buffer_base64_encode`).

## On a server

`GMQRCode` draws nothing, so it works in a game without a window. `show_debug_message(qrcode_to_text(code, "  ", "##"))` prints a code a
phone can read from a dark console, and `qrcode_create_buffer` makes the pixels.

## Speed

Times are in the [README](../README.md#speed). To keep a frame smooth:

- Make the code when the text changes, on a loading screen or behind a fade.
- `options.mask = 0` skips trying the eight mask patterns, most of the work. The code is just as valid; it may have a few more even
  areas, which makes it a little harder to read.
- Limit `version_max`. The time grows with the number of modules.

## HTML5

Everything works in a browser. Numbers in the results are plain numbers, not 64-bit ones, so they can be used in any sum.
