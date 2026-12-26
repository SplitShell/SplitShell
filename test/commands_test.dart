import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/controllers/commands.controllers.dart';
import 'package:splitshell/models/command.models.dart';
import 'package:splitshell/services/command_filter.services.dart';
import 'package:splitshell/services/storage.services.dart';

void main()
{
	late Directory dir;

	setUp(() async => dir = await Directory.systemTemp.createTemp('splitshell_test'));
	tearDown(() async => dir.delete(recursive: true));

	ProviderContainer container()
	{
		final c = ProviderContainer(overrides: [
			storageServiceProvider.overrideWithValue(StorageService(directory: () async => dir)),
		]);
		addTearDown(c.dispose);
		return c;
	}

	const git = SavedCommand(id: '1', name: 'Pull', category: 'Git', command: 'git pull');
	const build = SavedCommand(id: '2', name: 'Build', category: 'Flutter', command: 'flutter build windows');
	const misc = SavedCommand(id: '3', name: 'Lista', command: 'dir');

	test('JSON andata e ritorno', ()
	{
		const original = SavedCommand(
			id: 'x',
			name: 'Checkout',
			category: 'Git',
			command: 'git checkout {{branch}}',
			shellId: 'gitbash',
			params: [CommandParam(name: 'branch', label: 'Branch', type: ParamType.choice, defaultValue: 'main', choices: ['main', 'dev'])],
		);
		final copy = SavedCommand.fromJson(original.toJson())!;
		expect(copy.toJson(), original.toJson());
		expect(copy, original);
		expect(copy.copyWith(name: 'Altro') == original, isFalse);
	});

	test('vecchi parametri senza tipo: con scelte diventano "choice"', ()
	{
		final param = CommandParam.fromJson({'name': 'env', 'defaultValue': 'dev', 'choices': ['dev', 'prod']})!;
		expect(param.type, ParamType.choice);
		expect(CommandParam.fromJson({'name': 'x'})!.type, ParamType.text);
	});

	test('JSON non valido viene scartato', ()
	{
		expect(SavedCommand.fromJson({'name': 'senza id'}), isNull);
		expect(SavedCommand.fromJson('stringa'), isNull);
	});

	test('salva e ricarica da file', () async
	{
		final first = container();
		await first.read(commandsProvider.future);
		await first.read(commandsProvider.notifier).save(git);
		await first.read(commandsProvider.notifier).save(build);
		await first.read(commandsProvider.notifier).save(git.copyWith(name: 'Pull rebase'));
		await first.read(commandsProvider.notifier).delete('2');

		final second = container();
		final loaded = await second.read(commandsProvider.future);
		expect(loaded.map((c) => c.name), ['Pull rebase']);
	});

	test('file rovinato: messo da parte, si riparte da vuoto', () async
	{
		await File('${dir.path}${Platform.pathSeparator}${CommandsController.fileName}').writeAsString('{ non json');

		final loaded = await container().read(commandsProvider.future);
		expect(loaded, isEmpty);
		expect(dir.listSync().any((f) => f.path.contains('.corrupt-')), isTrue);
	});

	test('ricerca e raggruppamento', ()
	{
		final groups = CommandFilter.groupByCategory([misc, git, build]);
		expect(groups.keys, ['Flutter', 'Git', SavedCommand.noCategory]);

		expect(CommandFilter.search([misc, git, build], 'GIT').map((c) => c.id), ['1']);
		expect(CommandFilter.search([misc, git, build], 'windows').map((c) => c.id), ['2']);
		expect(CommandFilter.categories([misc, git, build]), ['Flutter', 'Git']);
	});

	test('cambio di nome: i dati di CmdHelper passano a SplitShell', () async
	{
		final old = Directory('${dir.path}${Platform.pathSeparator}CmdHelper');
		await old.create();
		await File('${old.path}${Platform.pathSeparator}commands.json').writeAsString('{"version":1,"commands":[]}');

		await StorageService.migrateLegacyData(appData: dir.path);

		final moved = File('${dir.path}${Platform.pathSeparator}SplitShell${Platform.pathSeparator}commands.json');
		expect(await moved.exists(), isTrue);
		expect(await old.exists(), isFalse);

		// Cartella nuova già presente: non si tocca niente.
		await old.create();
		await StorageService.migrateLegacyData(appData: dir.path);
		expect(await old.exists(), isTrue);
	}, skip: !Platform.isWindows);
}
