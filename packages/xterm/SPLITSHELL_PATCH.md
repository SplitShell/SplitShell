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
- negli appunti gli a capo sono quelli del sistema, incollando diventano Invio;
- le righe riempite di spazi dal programma restano separate: ConPTY le manda senza a capo e sembravano una riga sola;
- dopo un vero a capo la riga non risulta più la continuazione della precedente.

Test: `test/clipboard_test.dart`.

**Mouse nei programmi** (`ui/gesture/gesture_handler.dart`, `ui/scroll_handler.dart`, `ui/render.dart`, `core/mouse/reporter.dart`, `terminal.dart`):
- ai programmi che li chiedono arrivano anche passaggio del mouse e trascinamento (prima solo clic e rotellina);
- Shift + rotellina e rotellina orizzontale arrivano come rotellina sinistra/destra;
- con Shift premuto clic e trascinamento restano al terminale (selezione);
- la riga inviata parte dall'alto dello schermo e non dello storico; nel formato vecchio era spostata di uno.

Test: `test/mouse_test.dart`.

**Memoria** (`core/buffer/line.dart`, `core/buffer/buffer.dart`, `ui/paragraph_cache.dart`, `ui/painter.dart`, `ui/render.dart`):
- le righe occupano solo le celle scritte e, uscite dallo schermo, vengono compattate
  (1-4 byte per carattere, colori una volta per tratto invece di 16 byte per cella);
- cache dei caratteri disegnati: una per tutti i terminali con lo stesso font (prima una per pannello), massimo
  1.024 elementi invece di 10.240, liberati subito quando si scartano;
- lo sfondo non conta più nella cache e gli spazi non si disegnano.

Test: `test/memory_test.dart`.

Cartelle `bin/`, `example/`, `media/`, `script/`, `test/` e dipendenze di sviluppo rimosse.
