import 'package:xterm/xterm.dart';

import 'package:splitshell/theme/palette.theme.dart';

/// Il cursore è disegnato sopra il testo: semitrasparente, lascia leggere il carattere sotto.
const _cursorOpacity = 0.45;

/// Colori del terminale (xterm) ricavati dalla palette.
TerminalTheme terminalThemeFrom(AppPalette p)
{
	final a = p.ansi;
	return TerminalTheme(
		cursor: p.termCursor.withValues(alpha: _cursorOpacity),
		selection: p.termSelection,
		foreground: p.termForeground,
		background: p.termBackground,
		black: a[0],
		red: a[1],
		green: a[2],
		yellow: a[3],
		blue: a[4],
		magenta: a[5],
		cyan: a[6],
		white: a[7],
		brightBlack: a[8],
		brightRed: a[9],
		brightGreen: a[10],
		brightYellow: a[11],
		brightBlue: a[12],
		brightMagenta: a[13],
		brightCyan: a[14],
		brightWhite: a[15],
		searchHitBackground: p.warning,
		searchHitBackgroundCurrent: p.accent,
		searchHitForeground: p.onAccent,
	);
}
