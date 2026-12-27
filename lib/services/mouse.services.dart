import 'package:xterm/xterm.dart';

/// Rotellina nei programmi a schermo intero che leggono il mouse (es. Claude Code, vim, htop):
/// lo scorrimento lo fanno loro, il terminale deve solo inviare l'evento.
///
/// Sostituisce il gestore di xterm solo per la rotellina, perché quello:
/// - invia i codici 68/69 (Shift + rotellina) invece di 64/65, e molti programmi li ignorano;
/// - calcola la posizione rispetto alla finestra dell'app e non al pannello;
/// - invia un evento per ogni riga di spostamento, mentre i programmi scorrono più righe per evento.
class WheelMouseHandler implements TerminalMouseHandler
{
	/// Righe di spostamento per ogni evento inviato.
	static const _linesPerEvent = 3;

	/// Cella sotto il mouse, relativa al pannello (aggiornata dal widget del terminale).
	CellOffset? pointerCell;

	TerminalMouseButton? _lastButton;
	int _lines = 0;

	@override
	String? call(TerminalMouseEvent event)
	{
		// Programma che non legge la rotellina: null = xterm simula le frecce su/giù.
		if (!event.button.isWheel || !event.state.mouseMode.reportScroll) return defaultMouseHandler(event);

		if (event.button != _lastButton) _lines = 0;
		_lastButton = event.button;
		// Testo vuoto = evento gestito, niente da inviare.
		if (_lines++ % _linesPerEvent != 0) return '';
		return _report(event.button, pointerCell ?? event.position, event.state.mouseReportMode);
	}

	static String _report(TerminalMouseButton button, CellOffset cell, MouseReportMode mode)
	{
		final code = switch (button)
		{
			TerminalMouseButton.wheelUp => 64,
			TerminalMouseButton.wheelDown => 65,
			TerminalMouseButton.wheelLeft => 66,
			_ => 67,
		};
		// Le coordinate inviate partono da 1.
		final x = cell.x + 1;
		final y = cell.y + 1;
		// Nel formato vecchio ogni valore è un solo carattere ASCII: oltre il limite ci si ferma all'ultimo valido.
		String char(int value) => String.fromCharCode((value + 32).clamp(32, 126));

		return switch (mode)
		{
			MouseReportMode.sgr => '\x1b[<$code;$x;${y}M',
			MouseReportMode.urxvt => '\x1b[${code + 32};$x;${y}M',
			MouseReportMode.normal || MouseReportMode.utf => '\x1b[M${char(code)}${char(x)}${char(y)}',
		};
	}
}
