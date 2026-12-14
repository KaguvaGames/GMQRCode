/// GMQRCode demo app: persistent. Draws the tabs and runs the autotest.
show_debug_message("[GMQRCode demo] " + qrcode_get_version());

// GMQRCODE_AUTOTEST=1, -qrcode_autotest on the command line, or ?qrcode_autotest=1 in a browser
autotest = os_browser == browser_not_a_browser && environment_get_variable("GMQRCODE_AUTOTEST") != "";
for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("qrcode_autotest", parameter_string(_i)) > 0) autotest = true;
if (autotest) qrcode_autotest_begin();
