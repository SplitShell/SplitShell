import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/models/command.models.dart';
import 'package:splitshell/services/storage.services.dart';

final commandsProvider = AsyncNotifierProvider<CommandsController, List<SavedCommand>>(CommandsController.new);

/// Comandi salvati: caricati dal file JSON all'avvio, salvati a ogni modifica.
class CommandsController extends AsyncNotifier<List<SavedCommand>>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	static const fileName = 'commands.json';
	static const _version = 1;

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	Future<List<SavedCommand>> build() async
	{
		final data = await ref.read(storageServiceProvider).readJson(fileName);
		return _fromJson(data);
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	/// Aggiunge il comando o lo sostituisce se esiste già (stesso id).
	Future<void> save(SavedCommand command) async
	{
		final list = [...await future];
		final index = list.indexWhere((c) => c.id == command.id);
		if (index >= 0)
		{
			list[index] = command;
		}
		else
		{
			list.add(command);
		}
		await _update(list);
	}

	Future<void> delete(String id) async
	{
		final list = [...await future]..removeWhere((c) => c.id == id);
		await _update(list);
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	Future<void> _update(List<SavedCommand> list) async
	{
		state = AsyncData(list);
		await ref.read(storageServiceProvider).writeJson(fileName, {
			'version': _version,
			'commands': [for (final c in list) c.toJson()],
		});
	}

	static List<SavedCommand> _fromJson(Object? data)
	{
		if (data is! Map || data['commands'] is! List) return [];
		final result = <SavedCommand>[];
		for (final raw in data['commands'] as List)
		{
			final command = SavedCommand.fromJson(raw);
			if (command != null) result.add(command);
		}
		return result;
	}
}
