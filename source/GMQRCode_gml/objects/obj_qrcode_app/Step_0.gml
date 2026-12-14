if (autotest) qrcode_autotest_step();
else if (keyboard_check_pressed(vk_escape) && os_browser == browser_not_a_browser) game_end();
