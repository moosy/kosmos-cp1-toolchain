; =====================================================================
; Firmware 6.30, Block 1100 (0x1800–0x1FFF): LCD 2x16 an Port 5 und Debug-Anzeige
; A14 = 0: SCK des Flash ist hier low. Das stört nicht, solange CS# high ist (der Flash ist dann abgewählt);
; jeder Weg hinaus geht über die Sprungtabelle, und die setzt P1.1 wieder (ORL P1, #$32).
; Original-Routinen nur ohne Haken nach oben (enable_cp3_io, set/clear_status_bits, itoa,
; compute_effective_address): ein Haken (SEL MB1 / JMP) landete mit SCK = 0 in 1110.
; =====================================================================
                .org $1800              ; Block 1100
; ---------------------------------------------------------------------
; 6.30: Befehlskürzel für die Debug-Anzeige (LCD). Muss am Seitenanfang stehen: MOVP liest aus der eigenen Seite.
; lc_mnem: A = Abstand in der Seite (2 + 3 * Befehl + k, k = 0..2) -> A = Zeichen. Befehl 55 = „???“ (unbekannt).
; ---------------------------------------------------------------------
lc_mnem:        MOVP A, @A
                RET
                .db  $2d, $2d, $2d, $48, $4c, $54, $41, $4e, $5a, $56, $5a, $47   ;  0..3: --- HLT ANZ VZG
                .db  $41, $4b, $4f, $4c, $44, $41, $41, $42, $53, $41, $44, $44   ;  4..7: AKO LDA ABS ADD
                .db  $53, $55, $42, $53, $50, $55, $56, $47, $4c, $53, $50, $42   ;  8..11: SUB SPU VGL SPB
                .db  $56, $47, $52, $56, $4b, $4c, $4e, $45, $47, $55, $4e, $44   ; 12..15: VGR VKL NEG UND
                .db  $50, $31, $45, $50, $31, $41, $50, $32, $41, $4c, $49, $41   ; 16..19: P1E P1A P2A LIA
                .db  $41, $49, $53, $53, $49, $55, $50, $33, $45, $50, $34, $41   ; 20..23: AIS SIU P3E P4A
                .db  $50, $35, $41, $4f, $44, $52, $4f, $56, $46, $53, $45, $47   ; 24..27: P5A ODR OVF SEG
                .db  $41, $53, $31, $41, $53, $32, $41, $53, $33, $54, $53, $54   ; 28..31: AS1 AS2 AS3 TST
                .db  $4a, $53, $52, $52, $45, $54, $50, $53, $48, $50, $4f, $50   ; 32..35: JSR RET PSH POP
                .db  $50, $53, $4b, $46, $52, $44, $46, $57, $52, $54, $53, $45   ; 36..39: PSK FRD FWR TSE
                .db  $41, $44, $44, $53, $55, $42, $56, $47, $4c, $56, $47, $52   ; 40..43: ADD SUB VGL VGR
                .db  $56, $4b, $4c, $55, $4e, $44, $4f, $44, $52, $53, $45, $46   ; 44..47: VKL UND ODR SEF
                .db  $4a, $4f, $56, $5a, $55, $46, $4c, $43, $49, $4c, $43, $50   ; 48..51: JOV ZUF LCI LCP
                .db  $4c, $43, $5a, $4c, $43, $41, $4c, $43, $54, $3f, $3f, $3f   ; 52..55: LCZ LCA LCT ???
; 6.40: Texte fürs LCD (gleiche Seite wie lc_ptext, MOVP), mit 00 abgeschlossen
t_kosmos:       .db  $4b, $6f, $73, $6d, $6f, $73, $20, $43, $50, $31, $00   ; „Kosmos CP1“
t_vers:         .db  $56, $65, $72, $73, $69, $6f, $6e, $20, $20, $36, $2e, $34, $31, $00   ; „Version  6.41“
t_proj:         .db  $50, $72, $6f, $6a, $65, $6b, $74, $20, $00   ; „Projekt “
t_gel:          .db  $20, $67, $65, $6c, $61, $64, $65, $6e, $20, $20, $20, $20, $20, $20, $00   ; „ geladen      “
t_ges:          .db  $20, $67, $65, $73, $69, $63, $68, $65, $72, $74, $20, $20, $20, $20, $00   ; „ gesichert    “
; lc_ptext: Text ab R1 (Abstand in dieser Seite, <t_…) bis 00 ans LCD. R1 zeigt danach auf die 00.
lc_ptext:       MOV  A, R1
                MOVP A, @A
                JZ   lpt_e
                CALL lc_chr
                INC  R1
                JMP  lc_ptext
lpt_e:          RET

; lc_byte: R4 = Byte, MSB zuerst, dann ACK-Takt mit SDA = 0. R4 bleibt (8 x RL). Benutzt A, R3; R0 = 3, R2 = Schatten.
lc_byte:        MOV  R3, #8
lb_l:           MOV  A, R4
                RL   A
                MOV  R4, A
                JB0  lb_1
                MOV  A, R2
                JMP  lb_s
lb_1:           MOV  A, R2
                ORL  A, #$02
lb_s:           MOVX @R0, A             ; SDA = Bit, SCL = 0
                ORL  A, #$01
                MOVX @R0, A             ; SCL = 1
                ANL  A, #$fe
                MOVX @R0, A             ; SCL = 0
                DJNZ R3, lb_l
                MOV  A, R2              ; ACK: SDA = 0 (erst nach SCL = 0)
                MOVX @R0, A
                ORL  A, #$01
                MOVX @R0, A
                ANL  A, #$fe
                MOVX @R0, A
                RET

; lc_puls: A = PCF8574-Byte mit E = 1: einmal so, dann mit E = 0 (das LCD übernimmt bei der fallenden Flanke).
lc_puls:        MOV  R4, A
                MOV  R0, #3
                CALL lc_byte
                MOV  A, R4
                ANL  A, #$fb
                MOV  R4, A
                JMP  lc_byte

; lc_zu: STOP, dann IO aus wie das Original nach P5A.
lc_zu:          MOV  R0, #3
                MOV  A, R2
                MOVX @R0, A             ; SDA = 0, SCL = 0
                ORL  A, #$01
                MOVX @R0, A             ; SCL = 1
                ORL  A, #$02
                MOVX @R0, A             ; SDA steigt: STOP, Ruhe
                MOV  A, #$bf
                SEL  MB0
                CALL clear_status_bits  ; IO aus (Bit 6)
                SEL  MB1
                ANL  P2, #$7f
                RET

; lc_ziff: A = Wert -> Hunderter, Zehner, Einer nach LC_PUF..+2; R2 danach wieder der Schatten.
lc_ziff:        SEL  MB0
                CALL itoa               ; A = Hunderter, R4 = Zehner, R2 = Einer
                SEL  MB1
                MOV  R0, #LC_PUF
                MOV  @R0, A
                INC  R0
                MOV  A, R4
                MOV  @R0, A
                INC  R0
                MOV  A, R2
                MOV  @R0, A
                MOV  R0, #LAST_BYTE_P5
                MOV  A, @R0
                ANL  A, #$fc
                MOV  R2, A
                RET

; =====================================================================
; LCD 2x16 (HD44780) über I²C-Huckepack (PCF8574) an Port 5 (CP3-8155, Port C)
;   Klemme 1 = SCL (PC0), Klemme 2 = SDA (PC1). Klemmen 3..6 bleiben dem Programm (Schatten LAST_BYTE_P5).
;   Der CP1 schreibt nur: SCL und SDA werden hart getrieben (der PCF8574 dehnt den Takt nie). Im ACK-Takt gibt
;   der CP1 selbst 0 aus, der PCF8574 zieht ebenfalls auf 0, keiner arbeitet gegen den anderen. Ob quittiert
;   wurde, sieht der CP1 nicht.
;   PCF8574 -> LCD: P0 RS, P1 RW (immer 0), P2 E, P3 Licht, P4..P7 D4..D7. 4-Bit-Modus ohne Busy-Flag: ein Byte
;   über I²C dauert ~0,5 ms, länger als jeder LCD-Befehl außer Löschen/Heim (dort 2 ms Pause).
;   S_OVFAUS ($47): Bit 0 Überlauf aus, Bit 1 Debug an, Bit 2 Licht aus, Bits 4..6 = Adressbits A0..A2 XOR 7,
;   Bit 7 = PCF8574A ($38..$3F). 0 = Adresse $27, Licht an (init löscht $47 beim Einschalten).
;   In einer Übertragung (lc_auf .. lc_zu): R0 = 3 (Port C), R2 = Schatten (Klemmen 3..6, SCL = SDA = 0),
;   R3/R4 für lc_byte, R5 = Licht-Bit ($08 oder 0, bei Zeichen kurz + RS). R1 bleibt dem Aufrufer.
;   R6/R7 (Original: Ziffern, E/A-Stelle) bleiben unberührt.
;   Stapel: lc_init, lc_ein und d_zeigen nur aus Ebene 0 (Befehl, Debug-Haken): sie gehen bis 4 tief, + Interrupt 3.
; =====================================================================
                .equ LC_PUF,  $60       ; 16 Byte: LCT-Text, Ziffern (nur innerhalb eines Befehls)
                .equ LC_TMP,  $77       ; lc_cmd: Byte (S_ASZ, nur in AS1..AS3; nicht im LCT-Puffer $60..$6F)
                .equ D_Z,     $6b       ; Debug: Befehle bis zur nächsten Anzeige (darf verloren gehen)
                .equ D_BEF,   $6c       ; Debug: Befehlsteil der nächsten Zelle
                .equ D_ARG,   $6d       ; Debug: Argument; sonst Zwischenspeicher der LCD-Befehle
                .equ D_TAKT,  1         ; 6.40: Debug im Lauf: nach jedem Befehl anzeigen (Michael: Zeitlupe hilft)

; lc_auf: CP3-8155 als IO, R2 = Schatten, START, Adressbyte. R5 = Licht-Bit. R1 bleibt.
lc_auf:         SEL  MB0
                CALL enable_cp3_io      ; Status-Bits 4 und 6: der Interrupt stellt die Wahl danach wieder her
                SEL  MB1
                MOV  R0, #LAST_BYTE_P5
                MOV  A, @R0
                ORL  A, #$03            ; Ruhe merken: SCL = SDA = 1 (auch für ein späteres P5A k)
                MOV  @R0, A
                ANL  A, #$fc
                MOV  R2, A
                MOV  R0, #3
                ORL  A, #$03
                MOVX @R0, A             ; Ruhe
                ANL  A, #$fd
                MOVX @R0, A             ; START: SDA fällt bei SCL = 1
                ANL  A, #$fc
                MOVX @R0, A             ; SCL = 0
                MOV  R0, #S_OVFAUS
                MOV  A, @R0
                CPL  A
                ANL  A, #$04
                RL   A
                MOV  R5, A              ; Licht-Bit: $08 = an
                MOV  A, @R0
                SWAP A
                ANL  A, #$0f            ; Bits 0..2 = Adressbits XOR 7, Bit 3 = PCF8574A
                MOV  R4, A
                ANL  A, #$07
                XRL  A, #$27
                XCH  A, R4              ; R4 = $20..$27
                JB3  la_a
                MOV  A, R4
                JMP  la_s
la_a:           MOV  A, R4
                XRL  A, #$18            ; PCF8574A: $38..$3F
la_s:           RL   A                  ; Adressbyte zum Schreiben (Bit 0 = 0)
                MOV  R4, A
                MOV  R0, #3
                JMP  lc_byte

; lc_chr: A = Zeichen, lc_cmd: A = Befehl ans LCD (in einer Übertragung). R1 und F1 bleiben.
lc_chr:         INC  R5                 ; RS = 1
lc_cmd:         MOV  R0, #LC_TMP
                MOV  @R0, A
                MOV  R0, #$1e           ; 6.40: neue Zifferntaste (R6', vom Interrupt nur ~15 ms gehalten) nach
                MOV  A, @R0             ;   T_SPEICHER ($44) merken wie VZG, sonst verpasst TSE sie während langer
                JZ   lc_ohne            ;   LCD-Ausgaben (Debug: ~90 ms je Befehl). R6' bleibt stehen (CAL-Blättern
                ADD  A, #$f5            ;   liest es); TSE löscht beide, zählt also nicht doppelt.
                JC   lc_ohne            ; Code >= 11: keine Ziffer
                MOV  A, @R0
                MOV  R0, #$44
                MOV  @R0, A
lc_ohne:        MOV  R0, #LC_TMP
                MOV  A, @R0
                ANL  A, #$f0
                ORL  A, R5
                ORL  A, #$04            ; E = 1
                CALL lc_puls            ; hohes Halbbyte
                MOV  R0, #LC_TMP
                MOV  A, @R0
                SWAP A
                ANL  A, #$f0
                ORL  A, R5
                ORL  A, #$04
                CALL lc_puls            ; niedriges Halbbyte
                MOV  A, R5
                ANL  A, #$08            ; RS wieder 0
                MOV  R5, A
                RET

; lc_warte: R4 x 1 ms. Benutzt R3, R4.
lc_warte:       MOV  R3, #200
lw_l:           DJNZ R3, lw_l
                DJNZ R4, lc_warte
                RET

; lc_ein: A = LCD-Befehl als ganze Übertragung. Löschen (01) und Heim (02) mit 2 ms Pause.
lc_ein:         MOV  R0, #D_ARG
                MOV  @R0, A
                CALL lc_auf
                MOV  R0, #D_ARG
                MOV  A, @R0
lc_bef1:        CALL lc_cmd
                MOV  R0, #LC_TMP
                MOV  A, @R0
                ADD  A, #$fd            ; C = 1 bei Befehl 03 und mehr: keine Pause
                JC   le_zu
                MOV  R4, #2
                CALL lc_warte
le_zu:          JMP  lc_zu

; lc_init: LCD einrichten (4-Bit-Modus, 2 Zeilen, an ohne Cursor, rechts weiter, löschen). Ganze Übertragung.
lc_init:        CALL lc_auf
                MOV  A, #$34
                ORL  A, R5
                CALL lc_puls            ; 8-Bit-Modus (1), auch aus jedem halben Zustand heraus
                MOV  R4, #5
                CALL lc_warte
                MOV  A, #$34
                ORL  A, R5
                CALL lc_puls            ; (2)
                MOV  R4, #1
                CALL lc_warte
                MOV  A, #$34
                ORL  A, R5
                CALL lc_puls            ; (3)
                MOV  A, #$24
                ORL  A, R5
                CALL lc_puls            ; 4-Bit-Modus
                MOV  A, #$28
                CALL lc_cmd             ; 2 Zeilen, 5x8
                MOV  A, #$0c
                CALL lc_cmd             ; an, ohne Cursor
                MOV  A, #$06
                CALL lc_cmd             ; nach jedem Zeichen rechts weiter
                MOV  A, #$01
                JMP  lc_bef1            ; löschen, 2 ms, STOP

; lc_zahl3: A = Wert als drei Ziffern ans LCD, F1 = 1: führende Nullen als Leerzeichen. lc_zahl2: nur Zehner und
; Einer, mit Nullen. Benutzt R0..R4, LC_PUF; R1 bleibt nicht.
lc_zahl2:       CALL lc_ziff
                CLR  F1
                MOV  R1, #$61                ; LC_PUF + 1
                JMP  lz_l
lc_zahl3:       CALL lc_ziff
                MOV  R1, #LC_PUF
lz_l:           MOV  A, @R1
                JNZ  lz_z               ; Ziffer <> 0: ab hier keine Leerzeichen mehr
                MOV  A, R1
                XRL  A, #$62                ; LC_PUF + 2
                JZ   lz_0               ; die Einer immer als Ziffer
                JF1  lz_sp
lz_0:           CLR  A
lz_z:           CLR  F1
                ADD  A, #$30
                JMP  lz_aus
lz_sp:          MOV  A, #$20
lz_aus:         CALL lc_chr
                INC  R1
                MOV  A, R1
                XRL  A, #$63                ; LC_PUF + 3
                JNZ  lz_l
                RET

; lc_leer: R1 Leerzeichen ans LCD.
lc_leer:        MOV  A, #$20
                CALL lc_chr
                DJNZ R1, lc_leer
                RET

; ---------------------------------------------------------------------
; 6.30: LCD-Befehle (A = Befehl - 49, R1 -> Argument)
;   50 LCI a  LCD einrichten und löschen, Licht an. a = I²C-Adresse dezimal: 032..039 (PCF8574) oder
;             056..063 (PCF8574A); 000 = 039 ($27). Andere Werte: F-005.
;   51 LCP n  Schreibstelle: 000..015 Zeile 1, 016..031 Zeile 2. 253 Licht an, 254 Licht aus, 255 löschen.
;             Andere Werte: F-003.
;   52 LCZ f  Akku als Zahl an die Schreibstelle: f = 0 drei Stellen ohne führende Nullen („  7“), 1 mit
;             Vorzeichen wie ANZ 001 („-012“, „ 012“), sonst drei Stellen mit Nullen („007“). Kein Datum: F-005.
;   53 LCA x  ein Zeichen (ASCII): x = 0 das Low-Byte des Akkus, sonst x selbst (LCA 065 = „A“).
;   54 LCT x  Text aus dem Bilderbereich der eigenen Bank (wie SEF: ab 0x500 + x) bis 00 oder FF, höchstens
;             16 Zeichen. LCT 254: x aus dem Akku. Ohne Programmprojekt keine Wirkung.
; ---------------------------------------------------------------------
s_lcd:          DEC  A
                JZ   sl_lci             ; 50
                DEC  A
                JZ   sl_lcp             ; 51
                DEC  A
                JZ   sl_lcz             ; 52
                DEC  A
                JZ   sl_lca             ; 53
                DEC  A
                JZ   sl_lct             ; 54
                MOV  R4, #$02           ; F-002 wie das Original
                JMP  zu_show_error
sl_lci:         JMP  s_lci
sl_lcp:         JMP  s_lcp
sl_lcz:         JMP  s_lcz
sl_lca:         JMP  s_lca
sl_lct:         JMP  s_lct

s_lci:          MOVX A, @R1
                JZ   li_std
                MOV  R4, A
                ANL  A, #$f8
                XRL  A, #$20
                JZ   li_t               ; 032..039: A = 0
                XRL  A, #$18            ; = Adresse XOR $38
                JNZ  li_f005
                MOV  A, #$08            ; PCF8574A
li_t:           MOV  R3, A
                MOV  A, R4
                ANL  A, #$07
                XRL  A, #$07
                ORL  A, R3
                SWAP A                  ; Bits 4..6 Adressbits XOR 7, Bit 7 PCF8574A
li_std:         MOV  R4, A
                MOV  R0, #S_OVFAUS
                MOV  A, @R0
                ANL  A, #$03            ; Überlauf und Debug bleiben, Licht an
                ORL  A, R4
                MOV  @R0, A
                CALL lc_init
                JMP  zu_inc_pc
li_f005:        JMP  zu_error_f005

s_lcp:          MOVX A, @R1
                CPL  A
                JZ   lp_cls             ; 255
                DEC  A
                JZ   lp_aus             ; 254
                DEC  A
                JZ   lp_an              ; 253
                MOVX A, @R1
                ADD  A, #$e0
                JC   lp_f003            ; 032..252
                MOVX A, @R1
                ADD  A, #$f0            ; C = 1: Zeile 2, A = Spalte
                JC   lp_z2
                MOVX A, @R1
                ORL  A, #$80
                JMP  lp_bef
lp_z2:          ORL  A, #$c0
lp_bef:         CALL lc_ein
                JMP  zu_inc_pc
lp_cls:         MOV  A, #$01
                JMP  lp_bef
lp_f003:        JMP  zu_error_f003
lp_aus:         MOV  R0, #S_OVFAUS
                MOV  A, @R0
                ORL  A, #$04
                JMP  lp_licht
lp_an:          MOV  R0, #S_OVFAUS
                MOV  A, @R0
                ANL  A, #$fb
lp_licht:       MOV  @R0, A
                CALL lc_auf             ; R5 = neues Licht-Bit, R0 = 3
                MOV  A, R5
                MOV  R4, A
                CALL lc_byte            ; nur der PCF8574: E = 0, Licht neu
                CALL lc_zu
                JMP  zu_inc_pc

s_lcz:          MOV  R0, #ACCU
                MOV  A, @R0
                JNZ  lz_f005
                MOVX A, @R1
                MOV  R0, #D_ARG
                MOV  @R0, A
                CALL lc_auf
                MOV  R0, #D_ARG
                MOV  A, @R0
                CLR  F1
                JZ   lz_leer            ; 0: führende Leerzeichen
                DEC  A
                JZ   lz_vz              ; 1: Vorzeichen
                JMP  lz_zahl            ; sonst mit Nullen
lz_leer:        CPL  F1
lz_zahl:        MOV  R0, #ACCU_LSB
                MOV  A, @R0
lz_zahl2:       CALL lc_zahl3
                CALL lc_zu
                JMP  zu_inc_pc
lz_f005:        JMP  zu_error_f005
lz_vz:          MOV  R0, #ACCU_LSB
                MOV  A, @R0
                JB7  lz_minus
                MOV  A, #$20
                CALL lc_chr
                JMP  lz_zahl
lz_minus:       MOV  A, #$2d            ; -
                CALL lc_chr
                MOV  R0, #ACCU_LSB
                MOV  A, @R0
                CPL  A
                INC  A
                JMP  lz_zahl2

s_lca:          MOVX A, @R1
                JNZ  la_fest
                MOV  R0, #ACCU_LSB
                MOV  A, @R0
la_fest:        MOV  R0, #D_ARG
                MOV  @R0, A
                CALL lc_auf
                MOV  R0, #D_ARG
                MOV  A, @R0
                CALL lc_chr
                CALL lc_zu
                JMP  zu_inc_pc

s_lct:          MOVX A, @R1
                XRL  A, #254
                JNZ  lt_fest
                MOV  R0, #ACCU_LSB
                MOV  A, @R0
                JMP  lt_pos
lt_fest:        MOVX A, @R1
lt_pos:         MOV  R0, #F_ANF
                MOV  @R0, A
                MOV  R0, #S_PBANK
                MOV  A, @R0
                JZ   lt_nix
                JMP  zu_s_lctles        ; 1001 liest 16 Byte nach LC_PUF, weiter in s_lctaus (1100)
lt_nix:         JMP  zu_inc_pc

; s_lctaus: Text aus LC_PUF ans LCD (aus 1001 nach dem Lesen), bis 00 oder FF, höchstens 16 Zeichen.
s_lctaus:       CALL lc_auf
                MOV  R1, #LC_PUF
lt_l:           MOV  A, @R1
                JZ   lt_ende
                CPL  A
                JZ   lt_ende            ; FF: gelöschter Flash
                CPL  A
                CALL lc_chr
                INC  R1
                MOV  A, R1
                XRL  A, #$70                ; LC_PUF + 16
                JNZ  lt_l
lt_ende:        CALL lc_zu
                JMP  zu_inc_pc

; =====================================================================
; 6.30: Debug-Anzeige auf dem LCD (STEP 1 s halten schaltet um, siehe bedienung.asm s_step).
; Haken im Original: end_of_instr prüft nach jedem Befehl Status-Bit 7 (= Debug an) und kommt über dbg_haken
; hierher, A = Status. Bit 1 (STEP) oder Bit 0 (STP): anzeigen. Sonst läuft das Programm: nur alle D_TAKT Befehle
; anzeigen. Zurück immer nach dbg_weiter (Original, hinter dem JB7) mit A = Status: dort wie bisher STEP ->
; pc_handler, STP -> print_content_of_addr_0, sonst der nächste Befehl.
;   Zeile 1: „042 ADD 017“    nächster Befehl: PC, Kürzel, Argument (# bei festem Wert, Befehle 40..46)
;   Zeile 2: „A00.123 S03 V1“ Akku (Befehlsteil.Wert), Tiefe des JSR/PSH-Stapels, Ergebnis des letzten Vergleichs
; =====================================================================
s_dbg:          ANL  A, #$03
                JNZ  d_zeigen           ; angehalten: immer zeigen
                MOV  R0, #D_Z
                MOV  A, @R0
                DEC  A
                MOV  @R0, A
                JZ   d_zeigen
                MOV  R0, #STATUS
                MOV  A, @R0
                JMP  zu_dbg_weiter

; d_zeigen: Stand aufs LCD, danach je nach Status weiter (STEP: pc_handler, STP: Zelle 0, sonst nächster Befehl).
d_zeigen:       MOV  R0, #D_Z
                MOV  @R0, #D_TAKT
                MOV  R0, #PC
                MOV  A, @R0
                SEL  MB0
                CALL compute_effective_address  ; R1 -> Befehlsteil der Zelle, richtiger 8155
                SEL  MB1
                MOVX A, @R1
                MOV  R0, #D_BEF
                MOV  @R0, A
                INC  R1
                MOVX A, @R1
                INC  R0
                MOV  @R0, A             ; D_ARG
                CALL lc_auf
                MOV  A, #$80
                CALL lc_cmd             ; Zeile 1
                MOV  R0, #PC
                MOV  A, @R0
                CLR  F1
                CALL lc_zahl3
                MOV  A, #$20
                CALL lc_chr
                MOV  R0, #D_BEF
                MOV  A, @R0
                MOV  R1, A
                ADD  A, #$c9            ; Befehl - 55: C = 1 bei 55 und mehr
                JNC  dz_k
                MOV  R1, #55            ; „???“
dz_k:           MOV  A, R1
                ADD  A, R1
                ADD  A, R1
                ADD  A, #2              ; Abstand in der Seite von lc_mnem
                MOV  R1, A
                CALL lc_mnem
                CALL lc_chr
                INC  R1
                MOV  A, R1
                CALL lc_mnem
                CALL lc_chr
                INC  R1
                MOV  A, R1
                CALL lc_mnem
                CALL lc_chr
                MOV  R0, #D_BEF
                MOV  A, @R0
                ADD  A, #$d8            ; Befehl - 40
                JNC  dz_leer            ; < 40
                ADD  A, #$f9            ; C = 1 bei 47 und mehr
                JC   dz_leer
                MOV  A, #$23            ; # (fester Wert)
                JMP  dz_t
dz_leer:        MOV  A, #$20
dz_t:           CALL lc_chr
                MOV  R0, #D_ARG
                MOV  A, @R0
                CLR  F1
                CALL lc_zahl3
                MOV  R1, #5
                CALL lc_leer
                JMP  d_zeile2

d_zeile2:       MOV  A, #$c0
                CALL lc_cmd             ; Zeile 2
                MOV  A, #$41            ; A
                CALL lc_chr
                MOV  R0, #ACCU
                MOV  A, @R0
                CALL lc_zahl2
                MOV  A, #$2e            ; .
                CALL lc_chr
                MOV  R0, #ACCU_LSB
                MOV  A, @R0
                CLR  F1
                CALL lc_zahl3
                MOV  A, #$20
                CALL lc_chr
                MOV  A, #$53            ; S
                CALL lc_chr
                MOV  R0, #S_RSP
                MOV  A, @R0
                CALL lc_zahl2
                MOV  A, #$20
                CALL lc_chr
                MOV  A, #$56            ; V
                CALL lc_chr
                MOV  R0, #STATUS
                MOV  A, @R0
                SWAP A                  ; Bit 5 -> Bit 1
                RR   A                  ; -> Bit 0
                ANL  A, #$01
                ORL  A, #$30
                CALL lc_chr
                MOV  R1, #2
                CALL lc_leer
                CALL lc_zu
                MOV  R0, #STATUS
                MOV  A, @R0
                JB1  dz_step
                JMP  zu_dbg_weiter
dz_step:        MOV  R6, #$00           ; 6.40: nach STEP kein PC auf der Anzeige, auch kein Trennpunkt (dp_warte):
dz_warte:       MOV  R0, #$17           ;   eigene Warteschleife wie wait_key. AUFTRAG vom Pi: in die echte
                MOV  A, @R0             ;   Schleife (die nimmt ihn an)
                JNZ  dz_auftrag
                DEC  R0                 ; LEER = 1: Leerlauf (NIE 04 darf Aufträge geben)
                MOV  @R0, #$01
                MOV  R0, #$1e           ; R6' im Interrupt: Taste
                MOV  A, @R0
                JZ   dz_warte
                JMP  zu_wait_key2       ; Taste verteilen wie wait_key (R0 = 0x1e)
dz_auftrag:     MOV  R0, #$16           ; wie dp_warte bei einem Auftrag: kein Leerlauf, R0 -> AUFTRAG
                MOV  @R0, #$00
                INC  R0
                JMP  zu_wait_key2

; s_dbgschalt: STEP 1 s gehalten hat Debug umgeschaltet (bedienung.asm). An: LCD einrichten, Stand zeigen;
; aus: LCD löschen. Danach wie nach einem Schritt: pc_handler zeigt den PC (Status-Bit 1 = STEP, keine Ziffern).
s_dbgschalt:    MOV  R6, #$00           ; keine getippten Ziffern (pc_handler)
                MOV  A, #$02            ; wie STEP gedrückt
                SEL  MB0
                CALL set_status_bits
                SEL  MB1
                MOV  R0, #S_OVFAUS
                MOV  A, @R0
                JB1  ds_an
                MOV  A, #$01
                CALL lc_ein
                MOV  R0, #STATUS
                MOV  A, @R0
                JMP  zu_dbg_weiter
ds_an:          CALL lc_init
                JMP  d_zeigen

; =====================================================================
; 6.40: Meldungen beim Einschalten und bei CAL/CAS (immer: ob ein LCD dran ist, sieht der CP1 nicht).
; Alle aus Ebene 0 über die Tabelle angesprungen, zurück ebenso.
; =====================================================================
; lc_boot: aus s_boot nach der Versionsanzeige (1 s: das LCD ist längst wach). „Kosmos CP1“ / „Version  6.40“
lc_boot:        CALL lc_init
                CALL lc_auf
                MOV  R1, #<t_kosmos
                CALL lc_ptext
                MOV  A, #$c0
                CALL lc_cmd
                MOV  R1, #<t_vers
                CALL lc_ptext
                CALL lc_zu
                JMP  zu_f_boot

; lc_bcd: A = 0..99 -> Zehner/Einer als BCD nach LC_NR ($76). Vor lc_auf (itoa braucht R2).
                .equ LC_NR,   $76       ; S_ASY (nur in AS1..AS3)
lc_bcd:         SEL  MB0
                CALL itoa               ; R4 = Zehner, R2 = Einer
                SEL  MB1
                MOV  A, R4
                SWAP A
                ORL  A, R2
                MOV  R0, #LC_NR
                MOV  @R0, A
                RET

; lc_nr2: LC_NR als zwei Ziffern ans LCD
lc_nr2:         MOV  R0, #LC_NR
                MOV  A, @R0
                SWAP A
                ANL  A, #$0f
                ADD  A, #$30
                CALL lc_chr
                MOV  R0, #LC_NR
                MOV  A, @R0
                ANL  A, #$0f
                ADD  A, #$30
                JMP  lc_chr

; lc_name: Zeile 2 = 16 Byte Name ab F_NAME ($60); 00, FF und Steuerzeichen als Leerzeichen
lc_name:        MOV  A, #$c0
                CALL lc_cmd
                MOV  R1, #$60
ln_l:           MOV  A, @R1
                ADD  A, #$e0            ; C = 1 ab $20
                JNC  ln_sp
                MOV  A, @R1
                JB7  ln_sp              ; ab $80 (FF)
                JMP  ln_z
ln_sp:          MOV  A, #$20
ln_z:           CALL lc_chr
                INC  R1
                MOV  A, R1
                XRL  A, #$70
                JNZ  ln_l
                RET

; lc_bl: CAL blättern (aus bl_zeige, 1111): „Projekt 07“ / Name. Nummer = F_BANK, Name 16 Byte in F_NAME.
lc_bl:          MOV  R0, #F_BANK
                MOV  A, @R0
                CALL lc_bcd
                CALL lc_auf
                MOV  A, #$80
                CALL lc_cmd
                MOV  R1, #<t_proj
                CALL lc_ptext
                CALL lc_nr2
                MOV  R1, #6
                CALL lc_leer
                CALL lc_name
                CALL lc_zu
                JMP  zu_bl_zeige2

; lc_fertig: Projekt gesichert/geladen (aus 1011 k_lcdname, Name in F_NAME): „07 gesichert“ bzw. „07 geladen“ /
; Name. Nummer = VZ_N ($2A); VZ_ART ($29): 1 gesichert -> weiter k_bereit2, 2 geladen -> weiter kl_weiter (1001).
; VZ_ART wird gelöscht: k_bereit gilt auch für andere Aufträge (FNI, Autoboot), die sonst eine alte Meldung brächten.
lc_fertig:      MOV  R0, #$29           ; VZ_ART
                MOV  A, @R0
                MOV  @R0, #$00
                ANL  A, #$1f
                CLR  F1
                MOV  R1, #<t_ges
                DEC  A
                JZ   lf_t
                CPL  F1                 ; F1 = geladen
                MOV  R1, #<t_gel
lf_t:           MOV  R0, #$2a           ; VZ_N
                MOV  A, @R0
                CALL lc_bcd             ; R1 bleibt
                CALL lc_auf
                MOV  A, #$80
                CALL lc_cmd
                CALL lc_nr2
                CALL lc_ptext
                CALL lc_name
                CALL lc_zu
                JF1  lf_gel
                JMP  zu_k_bereit2
lf_gel:         CLR  F1
                JMP  zu_kl_weiter
