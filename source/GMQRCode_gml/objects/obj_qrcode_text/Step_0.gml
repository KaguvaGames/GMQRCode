if (keyboard_check(vk_control) && keyboard_check_pressed(ord("V")) && clipboard_has_text()) keyboard_string = clipboard_get_text();
if (keyboard_string != text) { text = keyboard_string; make(); }
