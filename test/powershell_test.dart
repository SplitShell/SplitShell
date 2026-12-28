import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/services/powershell.services.dart';
import 'package:splitshell/services/utils.services.dart';

void main()
{
	/// Esegue [commands] in una PowerShell vera, avviata come nei pannelli (senza profilo).
	Future<List<String>> run(List<String> commands) async
	{
		final process = await Process.start('powershell.exe', ['-NoLogo', '-NoProfile', ...PowerShellService.fullTablesArguments]);
		final output = process.stdout.transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter()).toList();
		process.stderr.drain<void>();
		for (final command in [...commands, 'exit']) process.stdin.writeln(command);
		await process.stdin.close();
		return output;
	}

	test('PowerShell: tabelle intere, il resto invariato', () async
	{
		final long = 'x' * 300;
		final results = await Future.wait([
			// Tabella con un valore lunghissimo: né accorciata né senza colonne.
			run(["[pscustomobject]@{first = 1; long = 'x' * 300; last = 'end'}"]),
			run(["[pscustomobject]@{first = 1; long = 'x' * 300; last = 'end'} | ft"]),
			run([r'@{list = 1..9}']),
			run([r"'text'; 1..2", r"cmd /c 'echo native'"]),
			// Senza una console vera PSReadLine aggiunge errori suoi (MethodInvocation): non contano.
			run([r'dir C:\missing_folder 2>$null', r'"ok=$?"', r'"errors=$(@($Error | ? { $_.CategoryInfo -notmatch "MethodInvocation" }).Count)"', "'fine'", r'"ok=$?"']),
			run(['dir | select Name, Mode']),
		]);

		expect(results[0], contains('    1 $long end'));
		expect(results[1], contains('    1 $long end'));
		expect(results[2], contains('list {1, 2, 3, 4, 5, 6, 7, 8, 9}'));
		expect(results[3], containsAllInOrder(['text', '1', '2', 'native']));
		expect(results[4], containsAllInOrder(['ok=False', 'errors=1', 'fine', 'ok=True']));
		// File e cartelle nella stessa tabella: una sola intestazione.
		expect(results[5].where((line) => line.startsWith('Name ')), hasLength(1));
	}, skip: !Utils.isWindows);
}
