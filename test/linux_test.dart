import 'dart:convert';
import 'dart:io';

import 'package:flutter_pty/flutter_pty.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/services/process.services.dart';
import 'package:splitshell/services/prompt.services.dart';
import 'package:splitshell/services/shells.services.dart';
import 'package:splitshell/services/single_instance.services.dart';
import 'package:splitshell/services/utils.services.dart';

/// I test sul terminale vero servono `libflutter_pty.so` compilata (vedi scripts/linux/build.sh).
final _hasPty = Platform.isLinux && Platform.environment['SPLITSHELL_PTY_TEST'] == '1';

/// Aspetta che [check] diventi vero (al massimo 5 secondi).
Future<bool> _eventually(bool Function() check) async
{
	for (var i = 0; i < 100; i++)
	{
		if (check()) return true;
		await Future<void>.delayed(const Duration(milliseconds: 50));
	}
	return false;
}

Pty _bash({List<String> arguments = const ['--norc'], StringBuffer? output})
{
	final pty = Pty.start('/bin/bash', arguments: arguments, workingDirectory: '/tmp', environment: {'PS1': r'$ '});
	pty.output.cast<List<int>>().transform(const Utf8Decoder(allowMalformed: true)).listen((s) => output?.write(s));
	return pty;
}

void _type(Pty pty, String text) => pty.write(utf8.encode(text));

void main()
{
	test('comando letto dai prompt di Linux', ()
	{
		String? command(String line) => PromptParser.commandFromPrompt(line);
		expect(command(r'luca@pc:~/negozio$ git status'), 'git status');
		expect(command(r'(venv) luca@pc:~/negozio$ pip list'), 'pip list');
		expect(command(r'[luca@fedora negozio]$ dnf search vim'), 'dnf search vim');
		expect(command('luca@pc negozio % ls'), 'ls');
		expect(command('pc% ls'), 'ls');
		expect(command('luca@pc ~/negozio (main)> ls'), 'ls');
		expect(command('❯ npm test'), 'npm test');
		expect(command('testo qualsiasi'), isNull);
		expect(command('50% fatto'), isNull);
	});

	test('cartella abbreviata con ~', ()
	{
		expect(Utils.shortenHome('/home/luca', home: '/home/luca'), '~');
		expect(Utils.shortenHome('/home/luca/x', home: '/home/luca'), '~/x');
		expect(Utils.shortenHome('/home/lucas', home: '/home/luca'), '/home/lucas');
	});

	test('shell trovate: nomi unici e nessuna voce finta', ()
	{
		final ids = [for (final s in ShellsService.detect()) s.id];
		expect(ids, contains('bash'));
		expect(ids.toSet().length, ids.length);
		expect(ids, isNot(contains('rbash')));
	}, skip: !Platform.isLinux);

	test('istanza unica: la seconda mostra la prima, --quit la chiude', () async
	{
		var shown = 0;
		var quit = 0;
		SingleInstance.onActivate = () => shown++;
		SingleInstance.onQuit = () => quit++;
		expect(await SingleInstance.acquire(), isTrue);
		addTearDown(SingleInstance.release);
		expect(await SingleInstance.acquire(), isFalse);
		expect((shown, quit), (1, 0));
		await SingleInstance.requestQuit();
		expect((shown, quit), (1, 1));
	}, skip: !Platform.isLinux);

	group('terminale vero', ()
	{
		test('comando in corso, cartella e shell annidata', () async
		{
			final pty = _bash();
			addTearDown(() => pty.kill(ProcessSignal.sigkill));
			expect(await _eventually(() => ProcessService.currentDirectory(pty.pid) == '/tmp'), isTrue);
			expect(ProcessService.hasRunningCommand(pty.pid), isFalse);

			_type(pty, 'cd /usr\r');
			expect(await _eventually(() => ProcessService.currentDirectory(pty.pid) == '/usr'), isTrue);

			_type(pty, 'sleep 30\r');
			expect(await _eventually(() => ProcessService.hasRunningCommand(pty.pid)), isTrue);
			_type(pty, '\x03');
			expect(await _eventually(() => !ProcessService.hasRunningCommand(pty.pid)), isTrue);

			// Una shell dentro la shell non è un comando, e la cartella è la sua.
			_type(pty, 'bash --norc\r');
			await Future<void>.delayed(const Duration(milliseconds: 500));
			_type(pty, 'cd /var\r');
			expect(await _eventually(() => ProcessService.currentDirectory(pty.pid) == '/var'), isTrue);
			expect(ProcessService.hasRunningCommand(pty.pid), isFalse);
		});

		test('SIGHUP chiude una shell interattiva', () async
		{
			final pty = _bash();
			expect(await _eventually(() => ProcessService.currentDirectory(pty.pid) == '/tmp'), isTrue);
			await Future<void>.delayed(const Duration(milliseconds: 300));
			pty.kill(ProcessSignal.sighup);
			expect(await pty.exitCode.timeout(const Duration(seconds: 5)), -1);
		});

		test('programma inesistente: il processo figlio termina', () async
		{
			final pty = Pty.start('/non/esiste');
			expect(await pty.exitCode.timeout(const Duration(seconds: 5)), 127);
		});

		test('uscita rilevata anche dopo Process.run', () async
		{
			await Process.run('true', []);
			final pty = _bash(arguments: ['-c', 'sleep 0.3']);
			expect(await pty.exitCode.timeout(const Duration(seconds: 5)), 0);
		});

		test('segnali ripristinati e descrittori rilasciati', () async
		{
			int descriptors() => Directory('/proc/self/fd').listSync(followLinks: false).length;
			final output = StringBuffer();
			final first = _bash(arguments: ['-c', r'grep -E "Sig(Blk|Ign)" /proc/self/status; sleep 0.3'], output: output);
			await first.exitCode;
			expect(RegExp(r'Sig(Blk|Ign):\s+0000000000000000').allMatches(output.toString()).length, 2, reason: output.toString());

			await Future<void>.delayed(const Duration(milliseconds: 300));
			final before = descriptors();
			for (var i = 0; i < 5; i++) await _bash(arguments: ['-c', 'true']).exitCode;
			expect(await _eventually(() => descriptors() <= before), isTrue);
		});
	}, skip: !_hasPty);
}
