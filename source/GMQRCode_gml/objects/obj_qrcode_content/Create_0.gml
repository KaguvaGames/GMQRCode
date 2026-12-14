/// The texts phones understand
kind = 0;
code = undefined;
text = "";
gml = "";

show = function(_kind)
{
    kind = _kind;
    switch (kind)
    {
        case 0:
            var _room = "";
            repeat (4) _room += string_char_at("ABCDEFGHJKLMNPQRSTUVWXYZ23456789", irandom_range(1, 32));
            text = qrcode_text_link("https://play.example/join", [["room", _room], ["name", "Ana & Leo"]]);
            gml = "qrcode_text_link(\"https://play.example/join\",\n    [[\"room\", \"" + _room + "\"], [\"name\", \"Ana & Leo\"]])";
            break;
        case 1:
            text = qrcode_text_wifi("Arcade; back room", "insert:coin");
            gml = "qrcode_text_wifi(\"Arcade; back room\", \"insert:coin\")";
            break;
        case 2:
            var _c = new QRCodeContact();
            _c.first_name = "Ana";
            _c.last_name = "Example";
            _c.organization = "Example Games, Inc.";
            _c.job_title = "Producer";
            _c.mobile = "+1 555 0100";
            _c.email = "ana@games.example";
            _c.link = "https://games.example";
            text = qrcode_text_contact(_c);
            gml = "contact = new QRCodeContact();\ncontact.first_name = \"Ana\"; ...\nqrcode_text_contact(contact)";
            break;
        case 3:
            var _e = new QRCodeEvent();
            _e.title = "Launch party";
            _e.start_time = date_create_datetime(2027, 3, 20, 20, 0, 0);
            _e.end_time = date_create_datetime(2027, 3, 20, 23, 30, 0);
            _e.place = "Arcade, Main Street 1";
            text = qrcode_text_event(_e);
            gml = "event = new QRCodeEvent();\nevent.title = \"Launch party\"; ...\nqrcode_text_event(event)";
            break;
        case 4:
            text = qrcode_text_email("support@games.example", "Bug report", "Level 3, the door does not open.");
            gml = "qrcode_text_email(\"support@games.example\", \"Bug report\",\n    \"Level 3, the door does not open.\")";
            break;
        case 5:
            text = qrcode_text_location(40.416775, -3.70379);
            gml = "qrcode_text_location(40.416775, -3.70379)";
            break;
    }
    code = qrcode_create(text);
};
show(0);
