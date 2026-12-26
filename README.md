# GMQRCode

Create QR codes inside a GameMaker game: join links, Wi-Fi, contacts, events or any data, in the game's own colours, with round modules
and a logo, and a check that says whether the result will still scan.

```gml
// Create
code = qrcode_create(qrcode_text_link("https://play.example/join", [["room", "K7QX"]]));

// Draw GUI
qrcode_draw(code, 40, 40, 320);
```

It only creates codes. To read them with a camera, see GMCamera.

## When to use it

**A good choice for:**

- Codes that are made during play: a link to join a room, a player's level or a Wi-Fi network.
- Codes in your game's colours with a logo, and a check that warns when they may not scan.
- Every platform, also the web: it is plain GML and one shader, with no account or internet.

**Better with something else:**

- A code that never changes, such as a link to your website: make the picture once and add it as a sprite.
- Reading codes with the camera: this only makes them, and GMCamera reads them.
- Phones as game controllers: GMPhoneController already has the join code and the controller page.

## Quick start

1. Copy the scripts `GMQRCode`, `GMQRCode_draw` and `GMQRCode_text` and the shader `shd_qrcode` from
   `source/GMQRCode_gml` into your project. Add `GMQRCode_kanji` if your codes hold Japanese text (20 KB).
2. Make a code in Create, or whenever its text changes. Draw it as often as you like.

| Script | For | Needs |
|---|---|---|
| `GMQRCode` | Making codes | nothing |
| `GMQRCode_draw` | Drawing, styles, logo, sprites, the scan check | `GMQRCode`, `shd_qrcode` |
| `GMQRCode_text` | The texts phones understand | nothing |
| `GMQRCode_kanji` | Japanese text in little room | `GMQRCode` |

[docs/GUIDE.md](docs/GUIDE.md) has recipes, [docs/API.md](docs/API.md) every function, struct and enum.

## What it does

| | Functions |
|---|---|
| Text, digits, bytes and Japanese, in the mix of modes that takes the fewest bits | `qrcode_create`, `qrcode_create_bytes`, `qrcode_create_segments` |
| All 40 versions, 4 levels of error correction and 8 masks, chosen by themselves or by you | `QRCodeOptions` |
| Micro QR (M1 to M4) | `QRCodeOptions.micro` |
| Long data over up to 16 codes (Structured Append) | `qrcode_create_split` |
| Draw a code; make a sprite, a surface or a buffer of pixels | `qrcode_draw`, `qrcode_create_sprite`, `_surface`, `_buffer` |
| Colours, gradient, rounded or dotted modules, round corners, a logo | `QRCodeStyle` |
| Will it scan? Contrast, border, size, and how much of the error correction the logo uses up | `qrcode_check_style`, `qrcode_get_logo_scale` |
| Links, Wi-Fi, contacts, phone, SMS, e-mail, places, events, all escaped | `qrcode_text_*` |

**Two limits are in the phones, not here.** Most phone cameras don't read Micro QR, and they show the pieces of a split text one by one instead
of joining them. Both are for readers you choose yourself. For players with a phone, use one normal code with a link.

**Not covered:** reading codes, rMQR and Model 1 codes, and FNC1 (GS1 and industry formats).

## Errors

A function that makes something returns `undefined` when it can't. `qrcode_last_error()` says why in words, `qrcode_last_error_code()`
as a `QRCodeError`. Nothing throws because a text is too long.

## Speed

Milliseconds to make a code with the best mask, and with a given one (`options.mask = 0`), in GameMaker's VM. The best of several tries:

| Version (characters) | Mac mini M1 | Windows PC, i7-7700HQ | Edge on that PC |
|---|---|---|---|
| 1 (11) | 1.1, 0.2 | 2.4, 0.4 | 8, 1 |
| 3 (35): a join link | 1.8, 0.4 | 4.5, 1.0 | 15, 4 |
| 5 (84) | 2.6, 0.8 | 5.7, 1.8 | 38, 6 |
| 10 (213) | 6.6, 2.1 | 26, 5 | 93, 19 |
| 20 (666) | 20, 8 | 63, 21 | 280, 52 |
| 40 (2331) | 94, 51 | 227, 91 | 924, 183 |

The Windows PC was busy with other builds, so its two columns are on the slow side. No phone has been measured.

Drawing costs one quad with a shader, whatever the size of the code.

### Why it is GML and not a native extension

A join code (version 3 to 5) takes 2 to 6 ms, once, when its text changes; in a browser one to three frames, or under one with a given
mask. C++ (not built, so not measured) would surely be faster, but nobody would notice, and it would cost a library to build, sign and ship for
each platform and another version for browsers.

Large codes are the exception: from about version 20 they take longer than a frame. Make those on a loading screen or with a given mask. Few phones read
the very large ones from a screen anyway: version 40 has 177 modules per side.

On a desktop, console or phone the mask search works on 52 modules at a time, in 64-bit numbers. Browsers have no fast 64-bit numbers, so there it goes
module by module. The test compares both ways.

## Demo

`source/GMQRCode_gml/GMQRCode.yyp`, for GameMaker LTS 2026 / 2024.14:

- **Text**: type anything and see its code, version and modes.
- **Style**: shapes, colours, a logo, and what the scan check says.
- **Content**: a join link, Wi-Fi, a contact, an event, an e-mail, a place, with the GML for each.
- **Several codes**: one text over 2 to 16 codes.

## Tests

The demo runs its own tests with `GMQRCODE_AUTOTEST=1` (in a browser, `?qrcode_autotest=1`) and writes `gmqrcode_autotest_log.txt` and its
pictures in the save folder.

| Command | Where |
|---|---|
| `tools/windows/run_windows.ps1` | Windows, logged in. `run_task.ps1` runs it from SSH |
| `bash tools/mac/run_mac.sh` | macOS |
| `tools/web/run_web.ps1` | HTML5, in a headless Edge on Windows |
| `bash tools/linux/run_linux.sh <folder of the Linux build>` | Linux |
| `python tools/check_pictures.py <output folder>` | Anywhere: reads the pictures with two decoders |

Two things are compared with programs that share nothing with this library:

- **Module by module, with other encoders.** 227 normal codes (every version at every level, every mask) that
  [segno](https://github.com/heuer/segno) and [qrcodegen](https://www.nayuki.io/page/qr-code-generator-library) both make the same, plus Micro QR and
  split codes from segno, and mixed modes, ECI and bytes from qrcodegen. The shortest mix of modes is compared with the best of every possible cut.
- **Picture by picture, with decoders.** zxing-cpp has to read every picture: all shapes, with and without a logo, and logos right at
  the limit of what error correction repairs. OpenCV reads them too, and what it misses is listed.

The reference corrects one mistake of segno 1.6.6, which pads eight bits too many when the data ends on a whole codeword; see
`tools/make_reference.py`.

### Results, 2026-12-12

| Platform | Autotest | Pictures read by zxing-cpp | by OpenCV |
|---|---|---|---|
| Windows 10 | 1919 pass, 0 fail | 83 of 83 | 41 of 72 |
| macOS (M1) | 1919 pass, 0 fail | 83 of 83 | 41 of 72 |
| iPhone 13 (iOS 27.2), real phone | 1919 pass, 0 fail | not read | not read |
| Pixel 9 (Android 17), real phone, 2026-12-22 | 1919 pass, 0 fail (40 s) | not read | not read |
| Ubuntu 24.04 (virtual machine) | 1919 pass, 0 fail | 83 of 83 | 41 of 72 |
| HTML5, headless Edge | 1705 pass, 0 fail | 83 of 83 | 41 of 72 |

HTML5 runs fewer checks because it has only one way to search for the mask. 28 of the 31 pictures OpenCV misses have round corner squares
(`finder_roundness`); the others are one long text, one in Japanese and one with a logo at the limit.

**Not tried yet:** a phone's camera reading a code off a real screen, the Android emulator, the iOS simulator and the compiled (YYC) output.
The Android test app is built with `tools/android/build_android.ps1 -Autotest`. The contacts, events
and Wi-Fi texts are compared letter by letter with their formats, but no phone has opened them.

## Building

Nothing to build. `python tools/make_api_docs.py` writes docs/API.md again from the comments, `python tools/make_reference.py` the reference codes and
`python tools/make_kanji.py` the table of Japanese characters.

## Support

GMQRCode is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

GMQRCode: free to use, also in games you sell. Your game's credits must say "Uses GMQRCode by Kaguva Games". See [LICENSE](LICENSE).
"QR Code" is a registered trademark of DENSO WAVE INCORPORATED.
