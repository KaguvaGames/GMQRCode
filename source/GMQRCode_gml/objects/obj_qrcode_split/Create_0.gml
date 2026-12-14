/// One long text over several codes (Structured Append)
text = "";
for (var _i = 1; _i <= 24; _i++) text += "Line " + string(_i) + " of a level that a player made and wants to give to a friend. ";
options = new QRCodeOptions();
options.level = QRCodeLevel.Low;
count = 6;
codes = qrcode_create_split(text, options, count);
