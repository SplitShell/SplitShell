import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/models/terminal_session.models.dart';
import 'package:splitshell/services/alt_code.services.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/widgets/terminal.widgets.dart';

void main()
{
	test('codici ALT: tabella OEM e ANSI', ()
	{
		expect(AltCodeComposer.decode('126'), '~');
		expect(AltCodeComposer.decode('0126'), '~');
		expect(AltCodeComposer.decode('96'), '`');
		// Conta il valore modulo 256.
		expect(AltCodeComposer.decode('382'), '~');
		expect(AltCodeComposer.decode('0'), '');
		// ß e á sono uguali in tutte le tabelle OEM occidentali (437, 850).
		expect(AltCodeComposer.decode('225'), 'ß');
		expect(AltCodeComposer.decode('160'), 'á');
		expect(AltCodeComposer.decode('1'), '☺');
		expect(AltCodeComposer.decode('0200'), 'È');
	}, skip: !Utils.isWindows);

	testWidgets('ALT+126 sul tastierino scrive la tilde, anche con Bloc Num spento', (WidgetTester tester) async
	{
		final session = TerminalSession(id: 'p', shell: const ShellInfo(id: 'x', name: 'x', executable: 'x'));
		final sent = <String>[];
		session.terminal.onOutput = sent.add;
		// Tasti arrivati alle scorciatoie dell'app: con ALT le frecce cambiano pannello.
		final shortcuts = <LogicalKeyboardKey>[];
		await tester.pumpWidget(ProviderScope(child: MaterialApp(
			theme: AppTheme.dark(),
			home: TerminalPane(session: session, onKeyEvent: (node, event)
			{
				if (event is KeyDownEvent) shortcuts.add(event.logicalKey);
				return KeyEventResult.ignored;
			}),
		)));
		session.focusNode.requestFocus();
		await tester.pump();

		Future<void> altCode(List<(LogicalKeyboardKey, PhysicalKeyboardKey)> keys) async
		{
			sent.clear();
			shortcuts.clear();
			await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
			for (final (logical, physical) in keys)
			{
				await tester.sendKeyDownEvent(logical, physicalKey: physical);
				await tester.sendKeyRepeatEvent(LogicalKeyboardKey.altLeft);
				await tester.sendKeyUpEvent(logical, physicalKey: physical);
			}
			expect(sent, isEmpty);
			await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
		}

		await altCode([
			(LogicalKeyboardKey.numpad1, PhysicalKeyboardKey.numpad1),
			(LogicalKeyboardKey.numpad2, PhysicalKeyboardKey.numpad2),
			(LogicalKeyboardKey.numpad6, PhysicalKeyboardKey.numpad6),
		]);
		expect(sent.join(), '~');

		await altCode([
			(LogicalKeyboardKey.end, PhysicalKeyboardKey.numpad1),
			(LogicalKeyboardKey.arrowDown, PhysicalKeyboardKey.numpad2),
			(LogicalKeyboardKey.arrowRight, PhysicalKeyboardKey.numpad6),
		]);
		expect(sent.join(), '~');
		expect(shortcuts, [LogicalKeyboardKey.altLeft]);

		// ALT da solo non scrive nulla.
		await altCode([]);
		expect(sent, isEmpty);

		await tester.pumpWidget(const SizedBox.shrink());
		session.dispose();
		await tester.pump();
	}, skip: !Utils.isWindows);
}
