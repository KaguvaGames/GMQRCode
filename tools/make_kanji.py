# Writes scripts/GMQRCode_kanji/GMQRCode_kanji.gml, the table of Kanji mode, from Python's own Shift JIS codecs:
#   python tools/make_kanji.py
import os

rows=[]
for hi in list(range(0x81,0xA0))+list(range(0xE0,0xEB)):
    base=(hi-0x81 if hi<0xA0 else hi-0xC1)*192
    s=''
    for lo in range(0x40,0xFD):
        c='!'
        b=bytes([hi,lo])
        try:
            a=b.decode('shift_jis'); d=b.decode('cp932')
            if a==d and len(a)==1 and 0x800<=ord(a)<0x10000: c=a
        except UnicodeDecodeError: pass
        s+=c
    s2=s.rstrip('!'); lead=len(s2)-len(s2.lstrip('!'))
    if s2: rows.append((base+lead,s2[lead:]))
n=sum(len(s)-s.count('!') for _,s in rows)
d = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'source', 'GMQRCode_gml', 'scripts', 'GMQRCode_kanji')
out='''// GMQRCode_kanji: lets qrcode_create write Japanese text in Kanji mode, 13 bits per character instead of 24. Optional: leave it out
// of games that make no codes with Japanese text, it adds 20 KB to them.
//
// Written by tools/make_kanji.py. Each row: the Kanji mode value of its first character, and the characters in the order of their values
// ("!" where there is none). The characters that Shift JIS and Windows-31J turn into different Unicode characters, such as the wave dash,
// are left out, and so are the Greek and Cyrillic letters: a text with any of those is written as UTF-8.

global.__qrcode_kanji_rows = [
'''+',\n'.join('    [%d, "%s"]'%r for r in rows)+'\n];\n'
assert '\\' not in ''.join(s for _,s in rows) and '"' not in ''.join(s for _,s in rows)
open(d+'/GMQRCode_kanji.gml','w',encoding='utf-8',newline='\n').write(out)
print(n,'characters',len(out.encode()))
