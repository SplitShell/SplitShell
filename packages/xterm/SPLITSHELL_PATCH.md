# Copia locale di xterm 4.0.0

Origine: https://pub.dev/packages/xterm (licenza MIT, vedi LICENSE).

## Modifiche
Cercare `SplitShell patch` nei file.

**Rotellina bloccata**: nei programmi a schermo intero (es. Claude Code, vim) la rotellina
smetteva di funzionare finché il terminale non veniva ricreato (es. con uno split).
Quando Flutter sostituisce la posizione di scorrimento (es. finestra spostata su un monitor
con un'altra scala), il setter `position` collegava `markNeedsLayout` invece di `_onScroll`.

Test: "rotellina: funziona ancora dopo un cambio di scala dello schermo" in `test/widget_test.dart`.

**Selezione fuori posto** (`ui/render.dart`, `ui/controller.dart`, `ui/gesture/`, `utils/circular_buffer.dart`, `core/buffer/line.dart`):
- dopo `clear` le righe rimaste avevano una posizione sbagliata: selezione disegnata molte righe più in basso;
- dopo uno scorrimento nei programmi a schermo intero le righe risultavano staccate: selezione assente;
- l'inizio del trascinamento era un punto dello schermo e non del testo: si spostava con output o rotellina;
- ultimo carattere escluso in alcune direzioni, caratteri larghi presi a metà;
- la selezione restava disegnata passando tra schermo normale e a schermo intero;
- ridimensionando dopo `clear` o con lo storico pieno le righe venivano mescolate o perse.

Test: `test/selection_test.dart`.

**Copia e incolla** (`core/buffer/buffer.dart`, `core/buffer/line.dart`, `terminal.dart`, `ui/shortcut/actions.dart`):
- le celle saltate dal cursore si copiano come spazi (prima sparivano);
- niente spazi inutili a fine riga; le righe andate a capo restano unite;
- negli appunti gli a capo sono quelli del sistema, incollando diventano Invio.

Test: `test/clipboard_test.dart`.

Cartelle `bin/`, `example/`, `media/`, `script/`, `test/` e dipendenze di sviluppo rimosse.
