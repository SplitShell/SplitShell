# Copia locale di xterm 4.0.0

Origine: https://pub.dev/packages/xterm (licenza MIT, vedi LICENSE).

## Modifica (solo `lib/src/ui/infinite_scroll_view.dart`)
Cercare `SplitShell patch` nel file.

**Rotellina bloccata**: nei programmi a schermo intero (es. Claude Code, vim) la rotellina
smetteva di funzionare finché il terminale non veniva ricreato (es. con uno split).
Quando Flutter sostituisce la posizione di scorrimento (es. finestra spostata su un monitor
con un'altra scala), il setter `position` collegava `markNeedsLayout` invece di `_onScroll`.

Test: "rotellina: funziona ancora dopo un cambio di scala dello schermo" in `test/widget_test.dart`.

Cartelle `bin/`, `example/`, `media/`, `script/`, `test/` e dipendenze di sviluppo rimosse.
