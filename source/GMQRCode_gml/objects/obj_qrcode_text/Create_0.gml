/// Type a text, get its code
text = "https://play.example/join?room=K7QX";
keyboard_string = text;
options = new QRCodeOptions();
code = undefined;
made_in = 0;

make = function()
{
    var _t = get_timer();
    code = qrcode_create(text, options);
    made_in = (get_timer() - _t) / 1000;
};
make();
