import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/controllers/shells.controllers.dart';
import 'package:splitshell/main.dart';
import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/services/storage.services.dart';
import 'package:splitshell/widgets/terminal.widgets.dart';

void main()
{
	late Directory dir;
	late SessionsController sessions;
	late String left;
	late String right;

	/// Testo ricevuto da ogni pannello.
	final received = <String, StringBuffer>{};
	String textOf(String id) => received[id].toString();

	setUp(() async => dir = await Directory.systemTemp.createTemp('splitshell_test'));
	tearDown(() async => dir.delete(recursive: true));

	/// Due pannelli affiancati, attivo quello a destra. La shell non esiste: contano solo i tasti.
	Future<void> open(WidgetTester tester) async
	{
		await tester.binding.setSurfaceSize(const Size(1360, 820));
		await tester.pumpWidget(ProviderScope(
			overrides: [
				detectedShellsProvider.overrideWithValue(const [ShellInfo(id: 'x', name: 'x', executable: 'C:/missing.exe')]),
				storageServiceProvider.overrideWithValue(StorageService(directory: () async => dir)),
			],
			child: const SplitShellApp(),
		));
		await tester.pump(const Duration(milliseconds: 100));

		final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp).first));
		sessions = container.read(sessionsProvider.notifier);
		sessions.split(Axis.horizontal);
		await tester.pump();
		await tester.pump(const Duration(milliseconds: 100));

		[left, right] = PaneTree.leaves(container.read(sessionsProvider).currentWindow!.root).toList();
		received.clear();
		for (final id in [left, right])
		{
			final buffer = received[id] = StringBuffer();
			sessions.terminalOf(id)!.terminal.onOutput = buffer.write;
		}
	}

	Future<void> close(WidgetTester tester) async
	{
		await tester.pumpWidget(const SizedBox.shrink());
		await tester.pump(const Duration(seconds: 3));
		await tester.binding.setSurfaceSize(null);
	}

	Future<void> prefix(WidgetTester tester) async
	{
		await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
		await tester.sendKeyEvent(LogicalKeyboardKey.keyB, character: '');
		await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
	}

	/// Scrive "as" senza aspettare che lo schermo si ridisegni.
	Future<void> type(WidgetTester tester) async
	{
		await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'a');
		await tester.sendKeyEvent(LogicalKeyboardKey.keyS, character: 's');
	}

	testWidgets('focus: prefisso + freccia, il primo carattere va nel pannello nuovo', (WidgetTester tester) async
	{
		await open(tester);
		await prefix(tester);
		await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
		await type(tester);
		expect((textOf(left), textOf(right)), ('as', ''));
		await close(tester);
	});

	testWidgets('focus: prefisso e poi clic, il primo carattere non è una scorciatoia', (WidgetTester tester) async
	{
		await open(tester);
		await prefix(tester);
		await tester.tap(find.byType(TerminalPane).first, kind: PointerDeviceKind.mouse);
		await type(tester);
		expect((textOf(left), textOf(right)), ('as', ''));
		await close(tester);
	});

	testWidgets('focus: freccia tenuta premuta, le ripetizioni non vanno alla shell', (WidgetTester tester) async
	{
		await open(tester);
		await prefix(tester);
		await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
		await tester.pump();
		await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
		await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
		await type(tester);
		expect((textOf(left), textOf(right)), ('as', ''));

		// Rilasciata, torna una freccia normale: anche tenuta premuta.
		await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
		await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
		await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
		expect(textOf(left), 'as\x1b[D\x1b[D');
		await close(tester);
	});

	testWidgets('focus: clic su un pannello con testo selezionato', (WidgetTester tester) async
	{
		await open(tester);
		final session = sessions.terminalOf(right)!;
		session.terminal.write('hello world');
		await tester.pump();
		final pane = find.byType(TerminalPane).last;
		final gesture = await tester.startGesture(tester.getTopLeft(pane) + const Offset(25, 12), kind: PointerDeviceKind.mouse);
		await gesture.moveBy(const Offset(40, 0));
		await gesture.moveBy(const Offset(40, 0));
		await gesture.up();
		await tester.pump(const Duration(seconds: 1));
		expect(session.controller.selection, isNotNull);

		FocusManager.instance.primaryFocus?.unfocus();
		await tester.pump();
		await tester.tap(pane, kind: PointerDeviceKind.mouse);
		await type(tester);
		expect((textOf(left), textOf(right)), ('', 'as'));
		await close(tester);
	});

	testWidgets('focus: dopo divisione e chiusura la tastiera resta al pannello attivo', (WidgetTester tester) async
	{
		await open(tester);
		sessions.closePane(right);
		await tester.pump();
		await tester.pump(const Duration(milliseconds: 100));
		await type(tester);
		expect(textOf(left), 'as');
		await close(tester);
	});
}
