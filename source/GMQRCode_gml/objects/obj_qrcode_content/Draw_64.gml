var _k = qd_choice(40, 90, 96, ["Join link", "Wi-Fi", "Contact", "Event", "E-mail", "Place"], kind);
if (_k != kind) show(_k);
qd_panel(40, 146, 620, 150, "GML");
qd_text(56, 186, gml);
qd_panel(40, 312, 620, 368, "What the code says");
qd_text(56, 352, qd_wrap(text, 64, 14));
qd_code(code, 690, 90, 550);
