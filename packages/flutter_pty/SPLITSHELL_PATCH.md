# Copia locale di flutter_pty 0.4.2

Origine: https://pub.dev/packages/flutter_pty (licenza MIT, vedi LICENSE).

Cercare `SplitShell patch` nei file.

## Modifiche Windows (`src/flutter_pty_win.c`)

1. **Riga di comando**: l'eseguibile veniva scritto due volte (es. PowerShell avviava
   una seconda PowerShell) e gli argomenti non erano tra virgolette (i percorsi con
   spazi, es. `C:\Program Files\Git\bin\bash.exe`, non funzionavano).
   Ora si usa solo argv, con le virgolette secondo le regole di Windows.
2. **UTF-8**: riga di comando, ambiente e cartella di lavoro ora sono convertiti
   correttamente in UTF-16 (prima i caratteri non ASCII si rompevano).
3. **Sleep(1000)** rimosso: bloccava l'interfaccia per 1 secondo a ogni nuovo terminale.
4. **Chiusura**: alla fine della shell si libera tutto (`pty_close`). Prima ogni pannello chiuso lasciava
   acceso un `conhost.exe`, con un thread e le sue risorse, fino alla chiusura dell'app.

## Modifiche Linux/macOS (`src/flutter_pty_unix.c`, `src/forkpty.c`)

1. **Shell inesistente**: il processo figlio ora termina con codice 127 (prima continuava
   come seconda copia dell'app).
2. **Descrittori**: lo slave viene chiuso nel processo padre e il master alla fine della
   shell (prima restavano aperti, insieme al thread di lettura).
3. **Segnali**: riportati ai valori normali prima di avviare la shell (Dart ignora SIGPIPE).
4. **Codice di uscita**: gestito il caso in cui Dart legge per primo l'uscita del processo.
5. **Scrittura**: le scritture parziali vengono completate.

Cartella `example/` rimossa.
