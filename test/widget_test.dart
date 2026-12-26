import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/controllers/shells.controllers.dart';
import 'package:splitshell/main.dart';
import 'package:splitshell/models/pane.models.dart';
import 'package:splitshell/models/settings.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/services/shells.services.dart';
import 'package:splitshell/services/storage.services.dart';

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
