"""6.30: LCD 2x16 (HD44780 hinter PCF8574) an Port 5: Befehle 50 LCI, 51 LCP, 52 LCZ, 53 LCA, 54 LCT.
Prüft den angezeigten Text im LCD-Modell des Simulators und den I²C-Verkehr (keine Verstöße, kein Gegeneinander)."""
import sys
sys.path.insert(0, '.')
from sim48 import CP1, SPIFlash, text
import verz6
ROM = open('cp1v6-eeprom.bin', 'rb').read()
HLT, AKO, LDA, ABS, SPU, P5A, OVF, ANZ = 1, 4, 5, 6, 9, 24, 26, 2
ADDK, SUBK = 40, 41
LCI, LCP, LCZ, LCA, LCT = 50, 51, 52, 53, 54
F_JOB, F_BANK, S_PBANK, S_OVFAUS, P5_SCHATTEN = 0x26, 0x2c, 0x5f, 0x47, 0x42
f = 0
def pruef(n, ok, i=''):
    global f; print(('  ok   ' if ok else '  FEHL ') + n + ('' if ok else f'  [{i}]')); f += not ok
def setze(m, n, w):
    chip, a = (m.intern, 2 * n) if n < 128 else (m.cp3, 2 * (n - 128))
    chip.ram[a:a + 2] = bytes(w)
def lauf(prog, ms=600, adresse=0x27, m=None, daten=None):
    m = m or CP1(ROM, True)
    lcd = m.lcd or m.lcd_anschliessen(adresse)
    for n, w in enumerate(prog): setze(m, n, w)
    for n, w in (daten or {}).items(): setze(m, n, w)
    t = m.us + 50_000
    m.drueck('run', t, 100)
    m.bis(t + ms * 1000)
    return m, lcd
def sauber(lcd): return not lcd.fehler and not lcd.fremde_adressen
def fehleranz(m): return text(m.anzeige())

# --- LCI, Text, Zeilen
m, lcd = lauf([(LCI, 0), (LCA, 72), (LCA, 97), (LCA, 108), (LCA, 108), (LCA, 111), (HLT, 0)])
pruef('LCI 000 + LCA: „Hallo“ in Zeile 1', lcd.zeile(0) == 'Hallo           ', lcd.text())
pruef('4-Bit-Modus eingestellt, 2 Zeilen, an, rechts weiter, gelöscht', not lcd.acht_bit and
      [b for b in lcd.befehle if b in (0x28, 0x0c, 0x06, 0x01)] == [0x28, 0x0c, 0x06, 0x01], [hex(b) for b in lcd.befehle])
pruef('I²C ohne Verstöße, nur Adresse $27', sauber(lcd), (lcd.fehler[:3], lcd.fremde_adressen[:3]))
pruef('Licht an', lcd.licht == 1)
pruef('Programm lief bis HLT (PC dahinter)', m.ram[0x38] == 7, m.ram[0x38])
pruef('Port 5 danach in Ruhe (SCL = SDA = 1), Schatten merkt es', m.cp3.pc & 3 == 3 and m.ram[P5_SCHATTEN] & 3 == 3, (hex(m.cp3.pc), hex(m.ram[P5_SCHATTEN])))

m, lcd = lauf([(LCI, 0), (LCP, 16), (LCA, 66), (LCP, 31), (LCA, 69), (LCP, 5), (LCA, 77), (HLT, 0)])
pruef('LCP 016 / 031 / 005: Zeile 2 Anfang und Ende, Zeile 1 Spalte 5', lcd.zeile(1) == 'B              E' and lcd.zeile(0) == '     M          ', lcd.text())
m, lcd = lauf([(LCI, 0), (LCA, 65), (LCP, 255), (LCA, 66), (HLT, 0)])
pruef('LCP 255 löscht, Schreibstelle wieder links oben', lcd.zeile(0) == 'B               ', lcd.text())
pruef('nach Löschen gewartet (1,52 ms)', sauber(lcd), lcd.fehler[:3])
m, lcd = lauf([(LCI, 0), (LCP, 254), (HLT, 0)])
pruef('LCP 254: Licht aus', lcd.licht == 0 and m.ram[S_OVFAUS] & 4, (lcd.licht, hex(m.ram[S_OVFAUS])))
m, lcd = lauf([(LCI, 0), (LCP, 254), (LCA, 88), (HLT, 0)])
pruef('Licht bleibt aus, auch beim Schreiben', lcd.licht == 0 and lcd.zeile(0)[0] == 'X', (lcd.licht, lcd.text()))
m, lcd = lauf([(LCI, 0), (LCP, 254), (LCP, 253), (HLT, 0)])
pruef('LCP 253: Licht wieder an', lcd.licht == 1)
m, lcd = lauf([(LCI, 0), (LCP, 254), (LCI, 0), (HLT, 0)])
pruef('LCI schaltet das Licht wieder an', lcd.licht == 1)
m, lcd = lauf([(LCI, 0), (LCP, 32), (HLT, 0)])
pruef('LCP 032: F 003', fehleranz(m).endswith('003'), fehleranz(m))
m, lcd = lauf([(LCI, 0), (LCP, 252), (HLT, 0)])
pruef('LCP 252: F 003', fehleranz(m).endswith('003'), fehleranz(m))

# --- LCZ
def zahl(akku, fmt, oben=0):
    m, lcd = lauf([(LCI, 0), (LDA, 100), (LCZ, fmt), (HLT, 0)], daten={100: (oben, akku)})
    return m, lcd, lcd.zeile(0)[:4].rstrip()
for akku, fmt, soll in [(7, 0, '  7'), (42, 0, ' 42'), (0, 0, '  0'), (255, 0, '255'), (100, 0, '100'), (105, 0, '105'),
                        (7, 2, '007'), (0, 2, '000'), (250, 2, '250'),
                        (12, 1, ' 012'), (244, 1, '-012'), (128, 1, '-128'), (127, 1, ' 127'), (0, 1, ' 000'), (255, 1, '-001')]:
    m, lcd, z = zahl(akku, fmt)
    pruef(f'LCZ {fmt:03d} mit {akku}: „{soll}“', z == soll, repr(z))
m, lcd, z = zahl(5, 0, oben=7)
pruef('LCZ mit Befehl im Akku: F 005', fehleranz(m).endswith('005'), fehleranz(m))
m, lcd = lauf([(LCI, 0), (AKO, 3), (LCZ, 0), (LCA, 0), (ABS, 60), (HLT, 0)])
pruef('Akku bleibt nach LCZ/LCA', m.intern.ram[121] == 3, m.intern.ram[121])

# --- LCA
m, lcd = lauf([(LCI, 0), (AKO, 0x2a), (LCA, 0), (LCA, 0x3d), (HLT, 0)])
pruef('LCA 000 = Akku („*“), LCA 061 = „=“', lcd.zeile(0)[:2] == '*=', lcd.text())

# --- LCI: Adressen
m, lcd = lauf([(LCI, 63), (LCA, 65), (HLT, 0)], adresse=0x3F)
pruef('LCI 063: PCF8574A an $3F', lcd.zeile(0)[0] == 'A' and sauber(lcd), (lcd.text(), lcd.fremde_adressen[:2]))
m, lcd = lauf([(LCI, 32), (LCA, 65), (HLT, 0)], adresse=0x20)
pruef('LCI 032: $20', lcd.zeile(0)[0] == 'A' and sauber(lcd), (lcd.text(), lcd.fremde_adressen[:2]))
m, lcd = lauf([(LCI, 56), (LCA, 65), (HLT, 0)], adresse=0x38)
pruef('LCI 056: $38', lcd.zeile(0)[0] == 'A' and sauber(lcd), (lcd.text(), lcd.fremde_adressen[:2]))
m, lcd = lauf([(LCI, 63), (LCA, 65), (HLT, 0)], adresse=0x27)
pruef('LCD auf $27 hört nicht zu, wenn LCI 063', lcd.zeile(0)[0] == ' ' and lcd.fremde_adressen and set(lcd.fremde_adressen) == {0x3F}, (lcd.text(), set(lcd.fremde_adressen)))
for a in (1, 31, 40, 55, 64, 255):
    m, lcd = lauf([(LCI, a), (HLT, 0)])
    pruef(f'LCI {a:03d}: F 005', fehleranz(m).endswith('005'), fehleranz(m))
m, lcd = lauf([(LCI, 63), (LCI, 0), (LCA, 65), (HLT, 0)])
pruef('LCI 000 nach LCI 063: wieder $27', lcd.zeile(0)[0] == 'A', lcd.text())

# --- OVF und LCD teilen sich 0x47
m, lcd = lauf([(LCI, 63), (OVF, 0), (AKO, 250), (ADDK, 10), (ABS, 60), (LCA, 65), (OVF, 1), (LCA, 66), (HLT, 0)], adresse=0x3F)
pruef('OVF 000/001 lassen Adresse und Licht in Ruhe', lcd.zeile(0)[:2] == 'AB' and m.intern.ram[121] == 4, (lcd.text(), m.intern.ram[121]))
m, lcd = lauf([(LCI, 63), (OVF, 0), (LCI, 0), (AKO, 250), (ADDK, 10), (ABS, 60), (HLT, 0)])
pruef('LCI lässt OVF 000 in Ruhe', m.intern.ram[121] == 4 and m.ram[0x38] == 7, (m.intern.ram[121], fehleranz(m)))

# --- Port 5: Klemmen 3..6 bleiben dem Programm
# (Port 5 steht nach dem Einschalten auf 1; P5A k mit Akku 0 zieht Klemme k auf 0)
m, lcd = lauf([(AKO, 0), (P5A, 4), (LCI, 0), (LCA, 65), (P5A, 6), (LCA, 66), (HLT, 0)])
pruef('Klemmen 4 und 6 überstehen LCD-Ausgaben, P5A 6 dazwischen wirkt', m.cp3.pc & 0x3F == 0x17 and lcd.zeile(0)[:2] == 'AB' and sauber(lcd),
      (hex(m.cp3.pc), lcd.text(), lcd.fehler[:2]))
# Klemme 3 = Bit 2 an, während das LCD schreibt
an = []
m = CP1(ROM, True); lcd = m.lcd_anschliessen()
orig = lcd.port
def mit(w): an.append(w); orig(w)
m.cp3.pc_haken = mit
for n, w in enumerate([(AKO, 0), (P5A, 3), (LCI, 0), (LCA, 65), (HLT, 0)]): setze(m, n, w)
t = m.us + 50_000; m.drueck('run', t, 100); m.bis(t + 400_000)
nach = an[an.index(next(w for w in an if not w & 4)):]
pruef('Klemme 3 bleibt während jeder I²C-Übertragung auf 0', not any(w & 4 for w in nach) and len(nach) > 100, len(nach))

# --- LCT: Text aus der Projektbank
def bank_anlegen(fl, b, prog, bilder):
    s = bytearray([0xFF]) * 0x1000
    for n in range(256): s[2*n:2*n+2] = bytes(prog[n]) if n < len(prog) else b'\x00\x00'
    s[0x200:0x210] = b'LCD-Test        '; s[0x210] = 0; s[0x211] = 0; s[0x212] = 0
    s[0x500:0x500 + len(bilder)] = bilder
    fl.m[b * 0x2000: b * 0x2000 + 0x1000] = s
TEXT = b'Hallo Welt\0Zweiter Text, lang!!!\0'
def geladen(prog, bilder=TEXT):
    fl = SPIFlash(); bank_anlegen(fl, 9, prog, bilder)
    verz6.setzen(fl, 0, verz6.verzeichnis({3: {'bank': 9, 'res': 4}}))
    m = CP1(ROM, True, flash=fl); lcd = m.lcd_anschliessen()
    m.bis(m.us + 1_500_000)
    m.ram[F_BANK] = 3; m.ram[F_JOB] = 4
    m.drueck('cal', m.us + 1000, 100); m.bis(m.us + 1_500_000)
    m.drueck('run', m.us + 1000, 100); m.bis(m.us + 800_000)
    return m, lcd
m, lcd = geladen([(LCI, 0), (LCT, 0), (LCP, 16), (LCT, 11), (HLT, 0)])
pruef('LCT 000: „Hallo Welt“ bis 00', lcd.zeile(0) == 'Hallo Welt      ', lcd.text())
pruef('LCT 011: höchstens 16 Zeichen', lcd.zeile(1) == 'Zweiter Text, la', lcd.text())
pruef('danach weiter bis HLT, I²C sauber', m.ram[0x38] == 5 and sauber(lcd), (m.ram[0x38], lcd.fehler[:2]))
m, lcd = geladen([(LCI, 0), (AKO, 6), (LCT, 254), (HLT, 0)])
pruef('LCT 254: Stelle aus dem Akku („Welt“)', lcd.zeile(0) == 'Welt            ', lcd.text())
m, lcd = geladen([(LCI, 0), (LCT, 200), (HLT, 0)])
pruef('LCT auf gelöschtem Flash (FF): nichts', lcd.zeile(0) == ' ' * 16 and m.ram[0x38] == 3, (lcd.text(), m.ram[0x38]))
m, lcd = lauf([(LCI, 0), (LCT, 0), (LCA, 65), (HLT, 0)])
pruef('LCT ohne Programmprojekt (getippt): keine Wirkung, weiter', lcd.zeile(0)[0] == 'A' and m.ram[0x38] == 4, (lcd.text(), m.ram[0x38]))

# --- kein LCD angeschlossen: Programme laufen trotzdem
m = CP1(ROM, True)
for n, w in enumerate([(LCI, 0), (LCA, 65), (LCZ, 0), (AKO, 9), (ABS, 60), (HLT, 0)]): setze(m, n, w)
t = m.us + 50_000; m.drueck('run', t, 100); m.bis(t + 400_000)
pruef('ohne LCD läuft das Programm durch', m.ram[0x38] == 6 and m.intern.ram[121] == 9, (m.ram[0x38], fehleranz(m)))
# --- Zeit
# --- Zeit je Zeichen (Simulator, 6 MHz)
m = CP1(ROM, True); lcd = m.lcd_anschliessen()
for n, w in enumerate([(LCI, 0)] + [(LCA, 65)] * 32 + [(HLT, 0)]): setze(m, n, w)
t = m.us + 50_000; m.drueck('run', t, 100)
m.bis(t + 3_000_000, halt=lambda c: c.ram[0x38] >= 2); t1 = m.us
m.bis(t + 3_000_000, halt=lambda c: c.ram[0x38] >= 34); t2 = m.us
print(f'  (LCA: {(t2 - t1) / 32 / 1000:.2f} ms je Zeichen samt Interpreter)')
pruef('32 x LCA in unter 0,2 s', t2 - t1 < 200_000, t2 - t1)
print('ALLES OK' if not f else f'{f} FEHLER'); sys.exit(1 if f else 0)
