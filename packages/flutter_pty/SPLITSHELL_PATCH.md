# Copia locale di flutter_pty 0.4.2

Origine: https://pub.dev/packages/flutter_pty (licenza MIT, vedi LICENSE).

## Modifiche (solo `src/flutter_pty_win.c`)
Cercare `SplitShell patch` nel file.

1. **Riga di comando**: l'eseguibile veniva scritto due volte (es. PowerShell avviava
   una seconda PowerShell) e gli argomenti non erano tra virgolette (i percorsi con
   spazi, es. `C:\Program Files\Git\bin\bash.exe`, non funzionavano).
   Ora si usa solo argv, con le virgolette secondo le regole di Windows.
2. **UTF-8**: riga di comando, ambiente e cartella di lavoro ora sono convertiti
   correttamente in UTF-16 (prima i caratteri non ASCII si rompevano).
3. **Sleep(1000)** rimosso: bloccava l'interfaccia per 1 secondo a ogni nuovo terminale.

Cartella `example/` rimossa.
