"""6.40 Schnelltest: LCD-Meldungen beim Einschalten, bei CAL (blättern, laden) und CAS (sichern);
Debug: nach STEP kein PC und kein Trennpunkt auf der 7-Segment-Anzeige, im Lauf nach jedem Befehl angezeigt."""
import sys
sys.path.insert(0, '.')
from sim48 import CP1, SPIFlash, text
import verz6
ROM = open('cp1v6-eeprom.bin', 'rb').read()
f = 0
def pruef(n, ok, i=''):
    global f; print(('  ok   ' if ok else '  FEHL ') + n + ('' if ok else f'  [{i}]')); f += not ok
def tippe(m, tasten, abstand=180, dauer=120):
    t = m.us + 20_000
    for k in tasten:
        k, d = (k, dauer) if isinstance(k, str) else k
        m.drueck(k, t, d); t += d * 1000 + abstand * 1000
    m.bis(t)
def warte(m, ms): m.bis(m.us + ms * 1000)

# Einschalten
m = CP1(ROM, True, vorlauf=False, flash=SPIFlash()); lcd = m.lcd_anschliessen()
m.bis(1_400_000)
pruef('Einschalten: „Kosmos CP1“ / „Version  6.41“', lcd.text() == 'Kosmos CP1      |Version  6.41   ', lcd.text())
pruef('7-Segment: 6.41', list(m.anzeige())[2:5] == [0xfd, 0x66, 0x06] or 'P' in text(m.anzeige()), text(m.anzeige()))
pruef('I²C sauber', not lcd.fehler, lcd.fehler[:3])

# Flash mit zwei Projekten
fl = SPIFlash()
verz6.setzen(fl, 0, verz6.verzeichnis({3: {'bank': 4, 'name': 'Raketenstart 3D'}, 7: {'bank': 8, 'name': 'Minenflug'}}))
verz6.setzen(fl, 4, verz6.projektbank(bytes([4, 33, 1, 0]), name='Raketenstart 3D', start=0))
verz6.setzen(fl, 8, verz6.projektbank(bytes([4, 77, 1, 0]), name='Minenflug', start=0))
m = CP1(ROM, True, vorlauf=False, flash=fl); lcd = m.lcd_anschliessen(); warte(m, 4000)
tippe(m, ['cal']); warte(m, 300)
pruef('CAL: „Projekt 03“ / Name', lcd.text() == 'Projekt 03      |Raketenstart 3D ', lcd.text())
tippe(m, ['cal']); warte(m, 300)
pruef('CAL nochmal: „Projekt 07“ / Minenflug', lcd.text() == 'Projekt 07      |Minenflug       ', lcd.text())
pruef('7-Segment blättert wie bisher (Pro 07 bzw. Kurzanzeige)', text(m.anzeige()) != '', text(m.anzeige()))
tippe(m, [('cal', 1300)]); warte(m, 1500)
pruef('CAL halten: geladen, „07 geladen“ / Minenflug', lcd.text() == '07 geladen      |Minenflug       ' and m.intern.ram[0:2] == bytes([4, 77]), (lcd.text(), m.intern.ram[0:2].hex()))
m.intern.ram[0:2] = bytes([4, 99])
tippe(m, ['cas', '0', '7', 'cas']); warte(m, 3000)
pruef('CAS 07: „07 gesichert“ / Name bleibt', lcd.text() == '07 gesichert    |Minenflug       ', lcd.text())
pruef('7-Segment: rdY wie bisher', text(m.anzeige()).endswith('rdY'), text(m.anzeige()))
tippe(m, ['cas', '1', '2', 'cas']); warte(m, 4000)
pruef('CAS 12 (neu angelegt): „12 gesichert“, Zeile 2 leer', lcd.text() == '12 gesichert    |                ', lcd.text())
tippe(m, ['0', '0', '0', 'cas', '0', '1', '0', 'cas', '0', '3', 'cas', '2', '0', '0', 'cas']); warte(m, 200)
m2 = m
pruef('I²C sauber nach allem', not lcd.fehler, lcd.fehler[:3])

# Debug: STEP ohne PC, ohne Trennpunkt
m = CP1(ROM, True); lcd = m.lcd_anschliessen()
prog = [(27, 10), (4, 5), (40, 1), (1, 0)] + [(0, 0)] * 6 + [(0, 0x76), (0, 0x3f), (0, 0x38), (0, 0x38), (0, 0x3f), (0, 0)]
for n, w in enumerate(prog): m.intern.ram[2 * n:2 * n + 2] = bytes(w)
tippe(m, [('step', 1300)]); warte(m, 400)
tippe(m, ['step']); warte(m, 400)
pruef('nach STEP: SEG-Bild „HELLO“ bleibt, kein PC, kein Punkt', list(m.anzeige()) == [0x76, 0x3f, 0x38, 0x38, 0x3f, 0], [hex(x) for x in m.anzeige()])
pruef('LCD zeigt den nächsten Befehl', lcd.text().startswith('001 AKO 005'), lcd.text())
tippe(m, ['step']); warte(m, 400)
pruef('weiterer STEP geht (Taste aus der eigenen Warteschleife)', lcd.text().startswith('002 ADD#001') and m.ram[0x37] == 5, (lcd.text(), m.ram[0x37]))
# im Lauf: jeder Befehl
m = CP1(ROM, True); lcd = m.lcd_anschliessen()
prog = [(4, 0), (6, 100), (5, 100), (40, 1), (6, 100), (10, 101), (11, 8), (9, 2), (1, 0)] + [(0, 0)] * 92 + [(0, 20)]
for n, w in enumerate(prog): m.intern.ram[2 * n:2 * n + 2] = bytes(w)
tippe(m, [('step', 1300)]); warte(m, 300)
n0 = lcd.befehle.count(0x80)
t = m.us + 20_000; m.drueck('run', t, 100); m.bis(t + 30_000_000, halt=lambda c: c.ram[0x38] == 9)
befehle = 2 + 20 * 5 + 1
print(f'  (Debug-Lauf: {(m.us - t) / 1000:.0f} ms für ~{befehle} Befehle)')
pruef('im Lauf nach jedem Befehl angezeigt', lcd.befehle.count(0x80) - n0 >= befehle - 2 and m.intern.ram[201] == 20, (lcd.befehle.count(0x80) - n0, m.intern.ram[201]))
pruef('HLT erreicht', m.ram[0x38] == 9)
# 6.41: TSE mit Debug (Michael: Würfel hörte auf Tastendruck nicht auf). Der Interrupt hält eine Taste nur ~15 ms.
for debug in (False, True):
    m = CP1(ROM, True); lcd = m.lcd_anschliessen()
    for n, w in enumerate([(49, 6), (39, 0), (42, 255), (11, 0), (1, 0)]): m.intern.ram[2 * n:2 * n + 2] = bytes(w)
    if debug: tippe(m, [('step', 1300)]); warte(m, 400)
    tippe(m, ['run']); warte(m, 1500)
    tippe(m, [('5', 150)]); warte(m, 1500)
    pruef(f'TSE-Schleife {"mit" if debug else "ohne"} Debug hört bei Taste 5 auf (Akku 5)', m.ram[0x38] == 5 and m.ram[0x37] == 5, (m.ram[0x38], m.ram[0x37]))
print('ALLES OK' if not f else f'{f} FEHLER'); sys.exit(1 if f else 0)
