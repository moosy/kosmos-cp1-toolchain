"""6.30: Debug-Anzeige auf dem LCD. STEP 1 s halten schaltet um; danach zeigt das LCD nach jedem Schritt
Zeile 1 „PPP BEF ARG“ (nächster Befehl) und Zeile 2 „Acc.vvv Sss Vv“ (Akku, Stapeltiefe, Vergleich).
Im Lauf alle D_TAKT Befehle. Ohne Debug darf nichts langsamer werden."""
import sys
sys.path.insert(0, '.')
from sim48 import CP1, text
ROM = open('cp1v6-eeprom.bin', 'rb').read()
HLT, ANZ, VZG, AKO, LDA, ABS, ADD, SUB, SPU, VGL, SPB = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11
JSR, RET, PSH, ADDK, LCI, LCA = 32, 33, 34, 40, 50, 53
STATUS, S_OVFAUS, PC = 0x3a, 0x47, 0x38
f = 0
def pruef(n, ok, i=''):
    global f; print(('  ok   ' if ok else '  FEHL ') + n + ('' if ok else f'  [{i}]')); f += not ok
def setze(m, n, w):
    chip, a = (m.intern, 2 * n) if n < 128 else (m.cp3, 2 * (n - 128))
    chip.ram[a:a + 2] = bytes(w)
def neu(prog, lcd=True):
    m = CP1(ROM, True)
    l = m.lcd_anschliessen() if lcd else None
    for n, w in enumerate(prog): setze(m, n, w)
    return m, l
def taste(m, k, ms=100, warte=400):
    t = m.us + 20_000; m.drueck(k, t, ms); m.bis(t + (ms + warte) * 1000)
def debug_um(m): taste(m, 'step', 1300, 500)

PROG = [(AKO, 5), (ADDK, 3), (ABS, 100), (JSR, 10), (VGL, 100), (HLT, 0), (0, 0), (0, 0), (0, 0), (0, 0),
        (PSH, 0), (RET, 0)]
m, lcd = neu(PROG)
debug_um(m)
pruef('STEP lang: Debug an (0x47 Bit 1, Status Bit 7)', m.ram[S_OVFAUS] & 2 and m.ram[STATUS] & 0x80, (hex(m.ram[S_OVFAUS]), hex(m.ram[STATUS])))
pruef('LCD eingerichtet und Stand gezeigt', lcd.text() == '000 AKO 005     |A00.000 S00 V0  ', lcd.text())
pruef('kein Befehl ausgeführt (PC 0, Akku 0)', m.ram[PC] == 0 and m.ram[0x37] == 0, (m.ram[PC], m.ram[0x37]))
pruef('6.40: 7-Segment zeigt nach STEP keinen PC (der steht im LCD)', not text(m.anzeige()).endswith('000'), text(m.anzeige()))
taste(m, 'step')
pruef('STEP: AKO ausgeführt, LCD zeigt den nächsten Befehl mit #', lcd.text() == '001 ADD#003     |A00.005 S00 V0  ', lcd.text())
taste(m, 'step')
pruef('STEP: ADD 3', lcd.text() == '002 ABS 100     |A00.008 S00 V0  ', lcd.text())
taste(m, 'step'); taste(m, 'step')
pruef('STEP: JSR -> Stapel 1, nächster Befehl PSH', lcd.text() == '010 PSH 000     |A00.008 S01 V0  ', lcd.text())
taste(m, 'step')
pruef('STEP: PSH -> Stapel 2', lcd.text()[17:] == 'A00.008 S02 V0  ', lcd.text())
pruef('6.40: 7-Segment zeigt keinen PC 011', not text(m.anzeige()).endswith('011'), text(m.anzeige()))
pruef('I²C sauber', not lcd.fehler, lcd.fehler[:3])

# Vergleich, Befehl im Akku, unbekannter Befehl
m, lcd = neu([(LDA, 3), (VGL, 4), (99, 7), (12, 34), (12, 34)]); debug_um(m)
taste(m, 'step')
pruef('Befehl im Akku: „A12.034“', lcd.text()[17:24] == 'A12.034', lcd.text())
m, lcd = neu([(AKO, 7), (ABS, 10), (VGL, 10), (99, 7)] + [(0, 0)] * 6 + [(0, 7)]); debug_um(m)
for _ in range(3): taste(m, 'step')
pruef('VGL gleich: V1; unbekannter Befehl 99: „???“', lcd.text() == '003 ??? 007     |A00.007 S00 V1  ', lcd.text())

# RUN mit Debug: gleiches Ergebnis wie ohne, LCD zeigt zwischendurch
SCHLEIFE = [(AKO, 0), (ABS, 100), (LDA, 100), (ADDK, 1), (ABS, 100), (VGL, 101), (SPB, 8), (SPU, 2), (HLT, 0)]
def laufzeit(debug, lcd=True, n=200):
    m, l = neu(SCHLEIFE + [(0, 0)] * 92 + [(0, n)], lcd)
    if debug: debug_um(m)
    t = m.us + 20_000; m.drueck('run', t, 100)
    m.bis(t + 60_000_000, halt=lambda c: c.ram[PC] == 9)
    return m, l, m.us - t
m0, _, t_ohne = laufzeit(False, lcd=False)
m1, l1, t_aus = laufzeit(False)
m2, l2, t_an = laufzeit(True, n=40)            # 6.40: LCD nach jedem Befehl (~90 ms), 200 Durchläufe sprengen das 60-s-Fenster
pruef('Schleife ohne Debug: 200 Durchläufe', m0.intern.ram[201] == 200 and m0.ram[PC] == 9, (m0.intern.ram[201], m0.ram[PC]))
pruef('Schleife mit Debug: gleiches Ergebnis (40 Durchläufe)', m2.intern.ram[201] == 40 and m2.ram[PC] == 9, (m2.intern.ram[201], m2.ram[PC]))
pruef('Debug aus: nicht langsamer als ohne LCD (±1 %)', abs(t_aus - t_ohne) <= t_ohne * 0.01, (t_ohne, t_aus))
print(f'  (Laufzeit {t_ohne / 1000:.0f} ms ohne Debug, {t_an / 1000:.0f} ms mit Debug für 40: Faktor je Durchlauf {t_an * 5 / t_ohne:.2f})')
pruef('LCD zeigte im Lauf zwischendurch den Stand', l2.zeichen > 100 and l2.text()[:3].isdigit(), (l2.zeichen, l2.text()))
pruef('HLT: Status-Bit 7 weg, Debug-Schalter bleibt', not m2.ram[STATUS] & 0x80 and m2.ram[S_OVFAUS] & 2, (hex(m2.ram[STATUS]), hex(m2.ram[S_OVFAUS])))
taste(m2, 'pc')                         # PC zeigen, dann neu starten bei 0? -> RUN macht beim PC weiter
m2.ram[PC] = 0; m2.intern.ram[201] = 3
t = m2.us + 20_000; m2.drueck('run', t, 100); m2.bis(t + 3_000_000, halt=lambda c: c.ram[PC] == 9)
pruef('RUN setzt Status-Bit 7 wieder (Debug läuft weiter)', l2.zeichen > 200 and m2.ram[S_OVFAUS] & 2, l2.zeichen)

# STP im Lauf: LCD zeigt den Stand, dann wie das Original (Zelle 0)
m, lcd = neu([(AKO, 1), (ABS, 100), (LDA, 100), (ADDK, 1), (ABS, 100), (SPU, 2)]); debug_um(m)
t = m.us + 20_000; m.drueck('run', t, 100); m.bis(t + 400_000)
m.drueck('stp', m.us + 1000, 100); m.bis(m.us + 300_000)
z = lcd.text()
pruef('STP im Lauf: LCD zeigt PC und Akku passend zum Stand', z[:3] == f'{m.ram[PC]:03d}' and z[21:24] == f'{m.ram[0x37]:03d}', (z, m.ram[PC], m.ram[0x37]))

# Debug wieder aus
m, lcd = neu(PROG); debug_um(m); taste(m, 'step'); debug_um(m)
pruef('STEP lang nochmal: Debug aus, LCD gelöscht', not m.ram[S_OVFAUS] & 2 and not m.ram[STATUS] & 0x80 and lcd.text() == ' ' * 16 + '|' + ' ' * 16,
      (hex(m.ram[S_OVFAUS]), hex(m.ram[STATUS]), lcd.text()))
pruef('beim Ausschalten kein Befehl ausgeführt', m.ram[PC] == 1, m.ram[PC])
taste(m, 'step')
pruef('danach STEP wie immer, LCD bleibt leer', m.ram[PC] == 2 and lcd.text().strip(' |') == '', (m.ram[PC], lcd.text()))
m, lcd = neu([(AKO, 7), (ABS, 100), (HLT, 0)]); taste(m, 'step', 150)
pruef('STEP kurz ohne Debug: ein Befehl wie im Original', m.ram[PC] == 1 and m.ram[0x37] == 7 and lcd.uebertragungen == 0, (m.ram[PC], lcd.uebertragungen))

# Programm-Ausgaben und Debug zusammen
m, lcd = neu([(LCI, 0), (LCA, 65), (HLT, 0)]); debug_um(m)
taste(m, 'run', 100, 600)
pruef('LCI/LCA im Debug-Lauf: läuft bis HLT', m.ram[PC] == 3 and not lcd.fehler, (m.ram[PC], lcd.fehler[:2]))
print('ALLES OK' if not f else f'{f} FEHLER'); sys.exit(1 if f else 0)
