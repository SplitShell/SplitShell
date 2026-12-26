import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'package:splitshell/services/utils.services.dart';

final storageServiceProvider = Provider<StorageService>((ref) => StorageService());

/// Salva e legge file JSON nella cartella dati dell'app.
/// - Scrittura sicura: prima su un file temporaneo, poi rinomina.
/// - File rovinato: viene messo da parte (non sovrascritto) e si riparte da vuoto.
class StorageService
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	final Future<Directory> Function() _directory;

	/// Le scritture sono messe in fila, una alla volta.
	Future<void> _queue = Future.value();

	StorageService({Future<Directory> Function()? directory}) : _directory = directory ?? defaultDirectory;

	/// Cartella dati: su Windows `%APPDATA%\SplitShell` (senza il nome dell'autore,
	/// che path_provider aggiungerebbe da CompanyName). Altrove la cartella standard del sistema.
	static Future<Directory> defaultDirectory() async
	{
		final appData = Utils.env('APPDATA');
		if (Utils.isWindows && appData != null) return Directory(Utils.joinPath([appData, 'SplitShell']));
		return getApplicationSupportDirectory();
	}

	/// Vecchie cartelle dati, dalla più recente: l'app si chiamava CmdHelper.
	static const legacyFolders = [['CmdHelper'], ['Alessio', 'CmdHelper']];

	/// Primo avvio dopo il cambio di nome: se la cartella nuova non esiste ancora,
	/// sposta lì quella vecchia (comandi, sessioni, impostazioni). Solo su Windows.
	/// [appData] si può cambiare nei test (di default `%APPDATA%`).
	static Future<void> migrateLegacyData({String? appData}) async
	{
		appData ??= Utils.env('APPDATA');
		if (!Utils.isWindows || appData == null) return;
		final target = Directory(Utils.joinPath([appData, 'SplitShell']));
		if (await target.exists()) return;

		for (final parts in legacyFolders)
		{
			final old = Directory(Utils.joinPath([appData, ...parts]));
			if (!await old.exists()) continue;
			try
			{
				await old.rename(target.path);
			}
			on FileSystemException
			{
				// Rinomina non riuscita (es. un file aperto): si copiano solo i file JSON.
				await target.create(recursive: true);
				await for (final entity in old.list())
				{
					if (entity is File && entity.path.endsWith('.json')) await entity.copy(Utils.joinPath([target.path, entity.uri.pathSegments.last]));
				}
			}
			return;
		}
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	/// Contenuto del file [name], o null se non esiste o non è leggibile.
	Future<Object?> readJson(String name) async
	{
		final file = await _file(name);
		if (!await file.exists()) return null;

		final String text;
		try
		{
			text = await file.readAsString();
		}
		on FileSystemException
		{
			return null;
		}

		try
		{
			return jsonDecode(text);
		}
		on FormatException
		{
			final stamp = DateTime.now().millisecondsSinceEpoch;
			await file.rename('${file.path}.corrupt-$stamp');
			return null;
		}
	}

	Future<void> writeJson(String name, Object? data)
	{
		final result = _queue.then((_) => _write(name, data));
		// Un errore non deve bloccare le scritture successive.
		_queue = result.catchError((Object _) {});
		return result;
	}

	/// Percorso completo del file [name] (utile per mostrarlo all'utente).
	Future<String> pathOf(String name) async => (await _file(name)).path;

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	Future<void> _write(String name, Object? data) async
	{
		final file = await _file(name);
		await file.parent.create(recursive: true);

		final temp = File('${file.path}.tmp');
		await temp.writeAsString(const JsonEncoder.withIndent('  ').convert(data), flush: true);
		await temp.rename(file.path);
	}

	Future<File> _file(String name) async
	{
		final dir = await _directory();
		return File(Utils.joinPath([dir.path, name]));
	}
}
