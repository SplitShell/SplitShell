import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/models/terminal_session.models.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/widgets/terminal.widgets.dart';

void main()
{
	late TerminalSession session;
	late List<String> sent;

	/// Come fa Claude Code: schermo intero, tutti gli eventi del mouse, formato SGR.
	const fullScreen = '\x1b[?1049h\x1b[?1000h\x1b[?1002h\x1b[?1003h\x1b[?1006h';

	Future<void> open(WidgetTester tester, String output) async
	{
		session = TerminalSession(id: 'p', shell: const ShellInfo(id: 'x', name: 'x', executable: 'x'));
		sent = [];
		session.terminal.onOutput = sent.add;
		await tester.pumpWidget(ProviderScope(child: MaterialApp(theme: AppTheme.dark(), home: TerminalPane(session: session))));
		session.terminal.write(output);
		await tester.pump();
	}

	Future<void> close(WidgetTester tester) async
	{
		await tester.pumpWidget(const SizedBox.shrink());
		session.dispose();
		await tester.pump(const Duration(seconds: 1));
	}

	/// Centro della cella dello schermo ([x], [y]).
	Offset cell(WidgetTester tester, int x, int y)
	{
		final box = tester.state<TerminalViewState>(find.byType(TerminalView)).renderTerminal;
		return box.localToGlobal(Offset(box.cellSize.width * (x + 0.5), box.cellSize.height * (y + 0.5)));
	}

	String take()
	{
		final text = sent.join();
		sent.clear();
		return text;
	}

	Future<void> drag(WidgetTester tester) async
	{
		final gesture = await tester.startGesture(cell(tester, 1, 0), kind: PointerDeviceKind.mouse);
		await gesture.moveTo(cell(tester, 4, 0));
		await gesture.moveTo(cell(tester, 6, 0));
		await gesture.up();
		await tester.pump(const Duration(seconds: 1));
	}

	testWidgets('mouse: il passaggio arriva una volta per cella, solo se richiesto', (WidgetTester tester) async
	{
		await open(tester, fullScreen);
		final mouse = TestPointer(1, PointerDeviceKind.mouse);
		await tester.sendEventToBinding(mouse.hover(cell(tester, 4, 6)));
		await tester.sendEventToBinding(mouse.hover(cell(tester, 4, 6) + const Offset(1, 1)));
		expect(take(), '\x1b[<35;5;7M');
		await tester.sendEventToBinding(mouse.hover(cell(tester, 5, 6)));
		expect(take(), '\x1b[<35;6;7M');

		session.terminal.write('\x1b[?1003l\x1b[?1002h');
		await tester.sendEventToBinding(mouse.hover(cell(tester, 8, 6)));
		expect(take(), isEmpty);
		await close(tester);
	});

	testWidgets('mouse: il trascinamento va al programma, con Shift seleziona', (WidgetTester tester) async
	{
		await open(tester, '${fullScreen}abcdefghij');
		await drag(tester);
		expect(take(), '\x1b[<0;2;1M\x1b[<32;5;1M\x1b[<32;7;1M\x1b[<0;7;1m');
		expect(session.controller.selection, isNull);

		await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
		take();
		await drag(tester);
		await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
		expect(take(), isEmpty);
		expect(session.terminal.buffer.getText(session.controller.selection), 'bcdefg');
		await close(tester);
	});

	testWidgets('mouse: un clic arriva una volta sola', (WidgetTester tester) async
	{
		await open(tester, fullScreen);
		await tester.tapAt(cell(tester, 2, 3), kind: PointerDeviceKind.mouse);
		await tester.pump(const Duration(seconds: 1));
		expect(take(), '\x1b[<0;3;4M\x1b[<0;3;4m');
		await tester.tapAt(cell(tester, 2, 3), kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
		await tester.pump(const Duration(seconds: 1));
		expect(take(), '\x1b[<2;3;4M\x1b[<2;3;4m');
		await close(tester);
	});

	testWidgets('mouse: nella shell normale si seleziona e non arriva niente', (WidgetTester tester) async
	{
		await open(tester, 'abcdefghij');
		await drag(tester);
		expect(take(), isEmpty);
		expect(session.terminal.buffer.getText(session.controller.selection), 'bcdefg');
		await close(tester);
	});

	testWidgets('mouse: la riga parte dall\'alto dello schermo, non dello storico', (WidgetTester tester) async
	{
		await open(tester, '${'riga\r\n' * 200}\x1b[?1003h\x1b[?1006h');
		await tester.pump();
		await tester.tapAt(cell(tester, 2, 3), kind: PointerDeviceKind.mouse);
		await tester.pump(const Duration(seconds: 1));
		expect(take(), '\x1b[<0;3;4M\x1b[<0;3;4m');
		await close(tester);
	});

	testWidgets('rotellina orizzontale e Shift + rotellina: sinistra = 66, destra = 67', (WidgetTester tester) async
	{
		await open(tester, fullScreen);
		final mouse = TestPointer(1, PointerDeviceKind.mouse);
		Future<Set<String>> wheel(Offset delta) async
		{
			await tester.sendEventToBinding(mouse.hover(cell(tester, 4, 6)));
			take();
			await tester.sendEventToBinding(mouse.scroll(delta));
			await tester.pump();
			return RegExp(r'<[^M]*').allMatches(take()).map((m) => m[0]!).toSet();
		}

		expect(await wheel(const Offset(100, 0)), {'<67;5;7'});
		expect(await wheel(const Offset(-100, 0)), {'<66;5;7'});
		await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
		expect(await wheel(const Offset(0, 100)), {'<67;5;7'});
		expect(await wheel(const Offset(0, -100)), {'<66;5;7'});
		// Linux e macOS scambiano già gli assi: non deve scorrere anche in verticale.
		expect(await wheel(const Offset(100, 0)), {'<67;5;7'});
		await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
		expect(await wheel(const Offset(0, 100)), {'<65;5;7'});
		await close(tester);
	});
}
