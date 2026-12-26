import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/services/process.services.dart';

void main()
{
	test('riconosce un comando in corso sotto una shell', () async
	{
		// cmd.exe che lancia ping: ping è un processo figlio che non è una shell.
		final shell = await Process.start('cmd.exe', ['/c', 'ping -n 6 127.0.0.1 > nul']);
		addTearDown(() => Process.killPid(shell.pid));
		await Future<void>.delayed(const Duration(milliseconds: 800));
		expect(ProcessService.hasRunningCommand(shell.pid), isTrue);

		// Una shell senza figli non ha comandi in corso.
		final idle = await Process.start('cmd.exe', ['/k']);
		addTearDown(() => Process.killPid(idle.pid));
		await Future<void>.delayed(const Duration(milliseconds: 500));
		expect(ProcessService.hasRunningCommand(idle.pid), isFalse);
	}, skip: !Platform.isWindows);
}
