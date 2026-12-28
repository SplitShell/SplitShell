import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/src/ui/render.dart';
import 'package:xterm/xterm.dart';

import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/models/terminal_session.models.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/widgets/terminal.widgets.dart';

void main()
{
	late TerminalSession session;

	Terminal terminal() => session.terminal;
	RenderTerminal render(WidgetTester tester) => tester.state<TerminalViewState>(find.byType(TerminalView)).renderTerminal;
	String selected()
	{
		final selection = session.controller.selection;
		return selection == null ? '' : terminal().buffer.getText(selection);
	}

	Future<void> open(WidgetTester tester) async
	{
		session = TerminalSession(id: 'p', shell: const ShellInfo(id: 'x', name: 'x', executable: 'x'));
		await tester.pumpWidget(ProviderScope(child: MaterialApp(theme: AppTheme.dark(), home: TerminalPane(session: session))));
	}

	Future<void> close(WidgetTester tester) async
	{
		await tester.pumpWidget(const SizedBox.shrink());
		session.dispose();
		await tester.pump(const Duration(seconds: 1));
	}

	/// Centro della cella che ora sullo schermo mostra la colonna [x] della riga assoluta [y].
	Offset cell(WidgetTester tester, int x, int y)
	{
		final box = render(tester);
		return box.localToGlobal(box.getOffset(CellOffset(x, y)) + box.cellSize.center(Offset.zero));
	}

	Future<TestGesture> press(WidgetTester tester, Offset at) => tester.startGesture(at, kind: PointerDeviceKind.mouse);

	Future<void> drag(WidgetTester tester, Offset from, Offset to) async
	{
		final gesture = await press(tester, from);
		await gesture.moveTo(Offset.lerp(from, to, 0.5)!);
		await gesture.moveTo(to);
		await gesture.up();
		await tester.pump();
	}

	int rowOf(String text) => [for (var i = 0; i < terminal().buffer.lines.length; i++) if (terminal().buffer.lines[i].getText().startsWith(text)) i].single;

	testWidgets('selezione: comprende le celle sotto il mouse, in ogni direzione', (WidgetTester tester) async
	{
		await open(tester);
		terminal().write('abcdefghij\r\nklmnopqrst\r\n');
		await tester.pump();

		await drag(tester, cell(tester, 2, 0), cell(tester, 5, 0));
		expect(selected(), 'cdef');
		await drag(tester, cell(tester, 5, 0), cell(tester, 2, 0));
		expect(selected(), 'cdef');
		// Riga sotto, colonna più a sinistra.
		await drag(tester, cell(tester, 7, 0), cell(tester, 2, 1));
		expect(selected(), 'hij\nklm');
		// Riga sopra, colonna più a destra.
		await drag(tester, cell(tester, 2, 1), cell(tester, 7, 0));
		expect(selected(), 'hij\nklm');
		await close(tester);
	});

	testWidgets('selezione: i caratteri larghi si prendono interi', (WidgetTester tester) async
	{
		await open(tester);
		terminal().write('a世界b\r\n');
		await tester.pump();
		await drag(tester, cell(tester, 0, 0), cell(tester, 1, 0));
		expect(selected(), 'a世');
		await drag(tester, cell(tester, 5, 0), cell(tester, 4, 0));
		expect(selected(), '界b');
		await close(tester);
	});

	testWidgets('selezione: l\'inizio resta sul testo se arriva output durante il trascinamento', (WidgetTester tester) async
	{
		await open(tester);
		for (var i = 0; i < 100; i++) { terminal().write('row$i.\r\n'); }
		await tester.pump();

		final gesture = await press(tester, cell(tester, 0, rowOf('row90.')));
		await gesture.moveTo(cell(tester, 4, rowOf('row90.')));
		expect(selected(), 'row90');
		for (var i = 100; i < 105; i++) { terminal().write('row$i.\r\n'); }
		await tester.pump();
		await gesture.moveTo(cell(tester, 4, rowOf('row92.')));
		expect(selected(), 'row90.\nrow91.\nrow92');
		await gesture.up();
		await close(tester);
	});

	testWidgets('selezione: segue la rotellina durante il trascinamento', (WidgetTester tester) async
	{
		await open(tester);
		for (var i = 0; i < 100; i++) { terminal().write('row$i.\r\n'); }
		await tester.pump();

		final start = rowOf('row90.');
		final gesture = await press(tester, cell(tester, 4, start));
		final at = cell(tester, 0, start - 2);
		await gesture.moveTo(at);
		expect(selected(), 'row88.\nrow89.\nrow90');
		// Mouse fermo: scorre solo il testo.
		await tester.sendEventToBinding(PointerScrollEvent(position: at, scrollDelta: Offset(0, -render(tester).lineHeight * 3)));
		await tester.pump();
		expect(selected(), startsWith('row85.\nrow86.'));
		expect(selected(), endsWith('row90'));
		await gesture.up();
		await close(tester);
	});

	testWidgets('selezione: al posto giusto dopo clear', (WidgetTester tester) async
	{
		await open(tester);
		for (var i = 0; i < 100; i++) { terminal().write('row$i.\r\n'); }
		terminal().write('\x1b[2J\x1b[3J\x1b[Hhello world');
		await tester.pump();
		await drag(tester, cell(tester, 0, 0), cell(tester, 4, 0));
		expect(session.controller.selection!.begin, const CellOffset(0, 0));
		expect(selected(), 'hello');
		await close(tester);
	});

	testWidgets('selezione: funziona nei programmi a schermo intero dopo uno scorrimento', (WidgetTester tester) async
	{
		await open(tester);
		terminal().write('\x1b[?1049h');
		for (var i = 0; i < 100; i++) { terminal().write('row$i.\r\n'); }
		await tester.pump();
		final row = rowOf('row90.');
		await drag(tester, cell(tester, 0, row), cell(tester, 4, row));
		expect(selected(), 'row90');
		expect(session.controller.selection!.begin.y, row);
		await close(tester);
	});

	testWidgets('selezione: sparisce entrando e uscendo da un programma a schermo intero', (WidgetTester tester) async
	{
		await open(tester);
		terminal().write('hello world\r\n');
		await tester.pump();
		await drag(tester, cell(tester, 0, 0), cell(tester, 4, 0));
		expect(selected(), 'hello');
		terminal().write('\x1b[?1049h');
		await tester.pump();
		expect(session.controller.selection, isNull);
		await close(tester);
	});

	/// Ogni riga deve sapere la propria posizione: da lì si disegna la selezione.
	void expectIndexes(Terminal terminal)
	{
		final lines = terminal.buffer.lines;
		for (var i = 0; i < lines.length; i++)
		{
			expect(lines[i].attached, isTrue, reason: 'riga $i');
			expect(lines[i].index, i);
		}
	}

	test('righe: posizione corretta dopo scorrimento, clear, inserimenti e storico pieno', ()
	{
		final terminal = Terminal(maxLines: 60)..resize(20, 10);
		void rows(int count) { for (var i = 0; i < count; i++) { terminal.write('row$i\r\n'); } }

		rows(30);
		expectIndexes(terminal);
		terminal.write('\x1b[2J\x1b[3J\x1b[H');
		expectIndexes(terminal);
		rows(200);
		expectIndexes(terminal);
		// Area di scorrimento parziale: su, giù, inserisci ed elimina righe.
		terminal.write('\x1b[3;8r\x1b[2S\x1b[3T\x1b[4;1H\x1b[2L\x1b[2M\x1b[8;1H\n\n\x1b[3;1H\x1bM\x1b[r');
		expectIndexes(terminal);
		terminal.write('\x1b[1;5r\x1b[5;1H\n\n\n\x1b[r');
		expectIndexes(terminal);
	});

	test('righe: ridimensionare con lo storico pieno o dopo clear non perde né mescola il testo', ()
	{
		final terminal = Terminal(maxLines: 60)..resize(20, 10);
		for (var i = 0; i < 95; i++) { terminal.write('row$i\r\n'); }
		terminal.resize(30, 10);
		expect(terminal.buffer.lines[0].getText(), 'row36');
		expect(terminal.buffer.lines[58].getText(), 'row94');
		expectIndexes(terminal);

		terminal.write('\x1b[2J\x1b[3J\x1b[Hhello');
		terminal.resize(20, 10);
		expect(terminal.buffer.lines[0].getText(), 'hello');
		expectIndexes(terminal);
	});
}
