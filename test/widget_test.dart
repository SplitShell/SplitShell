import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/controllers/shells.controllers.dart';
import 'package:splitshell/main.dart';
import 'package:splitshell/models/pane.models.dart';
import 'package:splitshell/models/session.models.dart';
import 'package:splitshell/models/settings.models.dart';
import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/models/terminal_session.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/services/shells.services.dart';
import 'package:splitshell/services/storage.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/widgets/terminal.widgets.dart';
import 'package:splitshell/widgets/window_switcher.widgets.dart';

void main()
{
	TestWidgetsFlutterBinding.ensureInitialized();

	late Directory dir;

	setUp(() async => dir = await Directory.systemTemp.createTemp('splitshell_test'));
	tearDown(() async => dir.delete(recursive: true));

	/// Nessuna shell: i pannelli esistono ma non avviano processi veri.
	List<Override> overrides() => [
		detectedShellsProvider.overrideWithValue(const []),
		storageServiceProvider.overrideWithValue(StorageService(directory: () async => dir)),
	];

	testWidgets('l\'app si apre sulla sezione Sessions', (WidgetTester tester) async
	{
		await tester.binding.setSurfaceSize(const Size(1360, 820));
		await tester.pumpWidget(ProviderScope(overrides: overrides(), child: const SplitShellApp()));
		await tester.pump();

		expect(find.text('Sessions'), findsOneWidget);
		expect(find.text('SAVED COMMANDS'), findsOneWidget);
		expect(find.text('No shell available'), findsOneWidget);
		// Le finestre sono nella barra di stato (stile tmux).
		expect(find.text('Insert'), findsOneWidget);
		await tester.binding.setSurfaceSize(null);
	});

	testWidgets('modalità Focus: spariscono colonna e barra di stato', (WidgetTester tester) async
	{
		await tester.binding.setSurfaceSize(const Size(1360, 820));
		await tester.pumpWidget(ProviderScope(overrides: overrides(), child: const SplitShellApp()));
		await tester.pump();

		final element = tester.element(find.byType(SplitShellApp));
		ProviderScope.containerOf(element).read(focusModeProvider.notifier).toggle();
		await tester.pump();

		expect(find.text('Sessions'), findsNothing);
		// Anche la barra in alto (logo e sezioni) sparisce: compare solo dal bordo superiore.
		expect(find.text('SAVED COMMANDS'), findsNothing);
		expect(find.text('Insert'), findsNothing);
		expect(find.text('No shell available'), findsOneWidget);
		await tester.binding.setSurfaceSize(null);
	});

	testWidgets('navigazione veloce: ricerca, frecce, Invio, Esc', (WidgetTester tester) async
	{
		await tester.binding.setSurfaceSize(const Size(960, 640));
		await tester.pumpWidget(ProviderScope(overrides: overrides(), child: const SplitShellApp()));
		final container = ProviderScope.containerOf(tester.element(find.byType(SplitShellApp)));
		final sessions = container.read(sessionsProvider.notifier);
		SessionsState state() => container.read(sessionsProvider);

		// main: main, logs. blog: main (ferma).
		sessions.newWindow(name: 'logs');
		final main = state().currentId!;
		sessions.newSession();
		final blog = state().currentId!;
		sessions.renameSession(blog, 'blog');
		sessions.selectSession(main);
		sessions.stopSession(blog);

		Future<void> toggle() async
		{
			container.read(windowSwitcherProvider.notifier).toggle();
			await tester.pumpAndSettle();
		}

		// Parte dalla finestra corrente (logs): giù = finestra di blog, che viene avviata.
		await toggle();
		expect(find.byType(WindowSwitcher), findsOneWidget);
		await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
		await tester.sendKeyEvent(LogicalKeyboardKey.enter);
		await tester.pumpAndSettle();
		expect(find.byType(WindowSwitcher), findsNothing);
		expect(state().currentId, blog);
		expect(state().running, contains(blog));

		// La ricerca guarda sessione e finestra insieme.
		await toggle();
		await tester.enterText(find.descendant(of: find.byType(WindowSwitcher), matching: find.byType(TextField)), 'main lo');
		await tester.sendKeyEvent(LogicalKeyboardKey.enter);
		await tester.pumpAndSettle();
		expect(state().currentWindow!.name, 'logs');

		// Esc non cambia finestra. Ctrl+K la sostituisce.
		await toggle();
		await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
		await tester.sendKeyEvent(LogicalKeyboardKey.escape);
		await tester.pumpAndSettle();
		expect(find.byType(WindowSwitcher), findsNothing);
		expect(state().currentWindow!.name, 'logs');
		await toggle();
		container.read(commandPaletteProvider.notifier).toggle();
		await tester.pumpAndSettle();
		expect(find.byType(WindowSwitcher), findsNothing);
		expect(container.read(commandPaletteProvider), isTrue);
		await tester.binding.setSurfaceSize(null);
	});

	testWidgets('rotellina: arriva ai programmi a schermo intero, storico negli altri casi', (WidgetTester tester) async
	{
		const shell = ShellInfo(id: 'x', name: 'x', executable: 'x');
		final session = TerminalSession(id: 'p', shell: shell);
		final sent = <String>[];
		session.terminal.onOutput = sent.add;
		// Pannello spostato rispetto alla finestra, come in uno split.
		await tester.pumpWidget(ProviderScope(
			overrides: overrides(),
			child: MaterialApp(
				theme: AppTheme.dark(),
				home: Padding(padding: const EdgeInsets.only(left: 300, top: 200), child: TerminalPane(session: session)),
			),
		));
		final view = tester.state<TerminalViewState>(find.byType(TerminalView));
		final render = view.renderTerminal;
		final mouse = TestPointer(1, PointerDeviceKind.mouse);
		// Al centro della cella (4, 6): in coordinate del protocollo 5;7.
		final cell = render.localToGlobal(Offset(render.cellSize.width * 4.5, render.cellSize.height * 6.5));
		Future<void> wheel(double lines) async
		{
			await tester.sendEventToBinding(mouse.hover(cell));
			await tester.sendEventToBinding(mouse.scroll(Offset(0, render.lineHeight * lines)));
			await tester.pumpAndSettle();
		}

		// Shell normale: scorre lo storico, alla shell non arriva niente.
		session.terminal.write(List.generate(300, (i) => 'riga $i\r\n').join());
		await tester.pump();
		final position = tester.state<ScrollableState>(find.descendant(of: find.byType(TerminalView), matching: find.byType(Scrollable))).position;
		final bottom = position.pixels;
		await wheel(-10);
		expect(position.pixels, lessThan(bottom));
		expect(sent, isEmpty);
		await wheel(20);
		expect(position.pixels, bottom);

		// Schermo intero con mouse (come Claude Code): rotellina su = 64, giù = 65, senza Shift.
		session.terminal.write('\x1b[?1049h\x1b[?1000h\x1b[?1002h\x1b[?1003h\x1b[?1006h');
		await tester.pump();
		await wheel(-3.5);
		// Prima il passaggio del mouse sulla cella (35), poi un solo evento della rotellina.
		expect(sent.join(), '\x1b[<35;5;7M\x1b[<64;5;7M');
		sent.clear();
		await wheel(6.5);
		expect(sent.join(), startsWith('\x1b[<65;5;7M'));
		sent.clear();

		// Schermo intero senza mouse (es. less): frecce simulate.
		session.terminal.write('\x1b[?1003l');
		await wheel(-3.5);
		expect(sent.join(), contains('\x1b[A'));

		await tester.pumpWidget(const SizedBox.shrink());
		session.dispose();
		await tester.pump();
	});

	testWidgets('rotellina: funziona ancora dopo un cambio di scala dello schermo', (WidgetTester tester) async
	{
		addTearDown(tester.view.reset);
		final session = TerminalSession(id: 'p', shell: const ShellInfo(id: 'x', name: 'x', executable: 'x'));
		final sent = <String>[];
		session.terminal.onOutput = sent.add;
		await tester.pumpWidget(ProviderScope(
			overrides: overrides(),
			child: MaterialApp(theme: AppTheme.dark(), home: TerminalPane(session: session)),
		));
		session.terminal.write('\x1b[?1049h\x1b[?1003h\x1b[?1006h');
		await tester.pump();

		final mouse = TestPointer(1, PointerDeviceKind.mouse);
		Future<String> wheelUp() async
		{
			sent.clear();
			final render = tester.state<TerminalViewState>(find.byType(TerminalView)).renderTerminal;
			await tester.sendEventToBinding(mouse.hover(tester.getCenter(find.byType(TerminalView))));
			await tester.sendEventToBinding(mouse.scroll(Offset(0, -render.lineHeight * 10)));
			await tester.pump();
			return sent.join();
		}
		expect(await wheelUp(), contains('\x1b[<64;'));

		// Finestra spostata su un monitor con un'altra scala: Flutter sostituisce la posizione di scorrimento.
		for (final ratio in [1.5, 1.0])
		{
			tester.view.devicePixelRatio = ratio;
			await tester.pump();
			// Solo rotellina in su: niente eventi arretrati o nella direzione sbagliata.
			expect(await wheelUp(), allOf(contains('\x1b[<64;'), isNot(contains('\x1b[<65;'))), reason: 'scala $ratio');
		}

		await tester.pumpWidget(const SizedBox.shrink());
		session.dispose();
		await tester.pump();
	});

	testWidgets('dimensione in ritardo da Windows: ignorata, lo scorrimento continua', (WidgetTester tester) async
	{
		final session = TerminalSession(id: 'p', shell: const ShellInfo(id: 'x', name: 'x', executable: 'x'));
		final terminal = session.terminal;
		final sent = <String>[];
		terminal.onOutput = sent.add;
		await tester.pumpWidget(ProviderScope(overrides: overrides(), child: MaterialApp(theme: AppTheme.dark(), home: TerminalPane(session: session))));
		final size = (terminal.viewWidth, terminal.viewHeight);

		terminal.write('\x1b[?1049h\x1b[?1003h\x1b[?1006h');
		// ConPTY rimanda la dimensione dopo ogni resize: può arrivare quando il pannello è già cambiato.
		terminal.write('\x1b[8;${size.$2 + 20};${size.$1 + 20}t');
		await tester.pump();
		expect((terminal.viewWidth, terminal.viewHeight), size);

		// Touchpad: il gesto deve arrivare al programma, non scorrere uno storico che non c'è.
		final touchpad = TestPointer(2, PointerDeviceKind.trackpad);
		const position = Offset(200, 200);
		await tester.sendEventToBinding(touchpad.panZoomStart(position));
		for (var i = 1; i <= 5; i++) await tester.sendEventToBinding(touchpad.panZoomUpdate(position, pan: Offset(0, i * 40)));
		await tester.sendEventToBinding(touchpad.panZoomEnd());
		await tester.pumpAndSettle();
		expect(sent.join(), contains('\x1b[<64;'));

		await tester.pumpWidget(const SizedBox.shrink());
		session.dispose();
		await tester.pump();
	});

	testWidgets('anteprima: non ridimensiona la shell', (WidgetTester tester) async
	{
		final terminal = Terminal()..resize(133, 41);
		var resized = false;
		terminal.onResize = (_, _, _, _) => resized = true;
		await tester.pumpWidget(ProviderScope(
			overrides: overrides(),
			child: MaterialApp(theme: AppTheme.dark(), home: Center(child: SizedBox(width: 200, height: 90, child: TerminalPreview(terminal: terminal)))),
		));
		terminal.write('ciao\r\n' * 100);
		await tester.pump();
		expect(resized, isFalse);
		expect((terminal.viewWidth, terminal.viewHeight), (133, 41));
	});

	test('rileva almeno una shell', ()
	{
		final shells = ShellsService.detect();
		expect(shells, isNotEmpty);
		for (final shell in shells) expect(File(shell.executable).existsSync(), isTrue);
		if (Platform.isWindows) expect(shells.any((s) => s.id == 'cmd'), isTrue);
	});

	test('sessioni: split, finestre e chiusure', ()
	{
		final container = ProviderContainer(overrides: overrides());
		addTearDown(container.dispose);
		final sessions = container.read(sessionsProvider.notifier);

		// Avvio: una sessione "main" con una finestra e un pannello.
		var state = container.read(sessionsProvider);
		expect(state.sessions.single.name, 'main');
		expect(state.running, contains(state.currentId));

		// Split: due pannelli, il nuovo è attivo.
		final newPane = sessions.split(Axis.horizontal)!;
		state = container.read(sessionsProvider);
		expect(PaneTree.leaves(state.currentWindow!.root), hasLength(2));
		expect(state.activePaneId, newPane);

		// Nuova finestra e ciclo tra le finestre.
		sessions.newWindow();
		state = container.read(sessionsProvider);
		expect(state.current!.windows, hasLength(2));
		sessions.cycleWindow(1);
		expect(container.read(sessionsProvider).current!.activeWindow.id, state.current!.windows.first.id);

		// Chiudere l'ultimo pannello di una finestra chiude la finestra.
		sessions.selectWindowAt(1);
		sessions.closeActivePane();
		expect(container.read(sessionsProvider).current!.windows, hasLength(1));

		// Nuova sessione, stop e cancellazione.
		sessions.newSession();
		state = container.read(sessionsProvider);
		expect(state.sessions, hasLength(2));
		final second = state.currentId!;
		sessions.stopSession(second);
		expect(container.read(sessionsProvider).running, isNot(contains(second)));
		sessions.deleteSession(second);
		expect(container.read(sessionsProvider).sessions, hasLength(1));

		// Eliminare l'ultima sessione ne crea una nuova vuota.
		sessions.deleteSession(container.read(sessionsProvider).currentId!);
		expect(container.read(sessionsProvider).sessions, hasLength(1));
	});

	test('scorciatoie: Ctrl+K apre la palette', ()
	{
		final container = ProviderContainer(overrides: overrides());
		addTearDown(container.dispose);
		container.read(sessionsProvider);
		expect(container.read(commandPaletteProvider), isFalse);
		container.read(commandPaletteProvider.notifier).toggle();
		expect(container.read(commandPaletteProvider), isTrue);
	});

	test('drag and drop: sessioni e finestre si riordinano', ()
	{
		final container = ProviderContainer(overrides: overrides());
		addTearDown(container.dispose);
		final sessions = container.read(sessionsProvider.notifier);

		// Tre sessioni: main, B, C.
		final b = (sessions..newSession()).state.currentId!;
		final c = (sessions..newSession()).state.currentId!;
		List<String> order() => [for (final s in container.read(sessionsProvider).sessions) s.id];
		final main = order().first;

		sessions.moveSession(2, 0);
		expect(order(), [c, main, b]);
		sessions.moveSession(0, 2);
		expect(order(), [main, b, c]);
		// Indici fuori range o senza spostamento: nessun cambiamento.
		sessions.moveSession(1, 1);
		sessions.moveSession(9, 0);
		expect(order(), [main, b, c]);

		// Finestre della sessione corrente (C): w0, w1, w2.
		sessions.newWindow();
		sessions.newWindow();
		List<String> windows() => [for (final w in container.read(sessionsProvider).current!.windows) w.id];
		final before = windows();
		sessions.moveWindow(c, 0, 2);
		expect(windows(), [before[1], before[2], before[0]]);
		// La finestra attiva non cambia spostandola.
		expect(container.read(sessionsProvider).current!.activeWindowId, before[2]);
	});

	test('ultimo comando: spegnendo l\'impostazione viene cancellato', () async
	{
		final saved = {
			'version': 1,
			'sessions': [
				{
					'id': 's1',
					'name': 'main',
					'activeWindowId': 'w1',
					'windows': [
						{'id': 'w1', 'name': 'main', 'activePaneId': 'p1', 'root': {'type': 'leaf', 'id': 'p1', 'lastCommand': 'npm run dev'}},
					],
				},
			],
		};
		final container = ProviderContainer(overrides: [...overrides(), initialSessionsProvider.overrideWithValue(saved)]);
		addTearDown(container.dispose);

		PaneLeaf leaf() => PaneTree.findLeaf(container.read(sessionsProvider).currentWindow!.root, 'p1')!;
		expect(leaf().lastCommand, 'npm run dev');

		await container.read(settingsProvider.notifier).update((s) => s.copyWith(rememberLastCommand: false));
		expect(leaf().lastCommand, isNull);
	});

	test('dove eseguire: etichette', ()
	{
		expect(RunTarget.values.map((t) => t.label), ['Active pane', 'New pane', 'New window']);
	});
}
