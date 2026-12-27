import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/models/pane.models.dart';
import 'package:splitshell/models/session.models.dart';
import 'package:splitshell/models/settings.models.dart';
import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/services/prompt.services.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/palette.theme.dart';

void main()
{
	test('temi: chiaro e scuro usano la loro palette', ()
	{
		final light = AppTheme.light();
		final dark = AppTheme.dark();
		expect(light.brightness, Brightness.light);
		expect(dark.brightness, Brightness.dark);
		expect(light.extension<AppPalette>(), same(AppPalette.light));
		expect(dark.extension<AppPalette>(), same(AppPalette.dark));
		// Un accento scelto dall'utente vale per entrambi i temi.
		expect(AppTheme.light(accent: const Color(0xFF5B9DFF)).extension<AppPalette>()!.accent, const Color(0xFF5B9DFF));
	});

	test('albero pannelli: JSON andata e ritorno', ()
	{
		const tree = PaneSplit(
			's1',
			axis: Axis.horizontal,
			ratio: 0.3,
			first: PaneLeaf('a', shellId: 'pwsh', cwd: r'C:\progetti'),
			second: PaneSplit('s2', axis: Axis.vertical, first: PaneLeaf('b', shellId: 'cmd'), second: PaneLeaf('c')),
		);
		final restored = PaneTree.fromJson(PaneTree.toJson(tree))!;

		expect(PaneTree.toJson(restored), PaneTree.toJson(tree));
		expect(PaneTree.leaves(restored), ['a', 'b', 'c']);
		expect(PaneTree.findLeaf(restored, 'a')!.cwd, r'C:\progetti');
	});

	test('albero pannelli: parti non valide scartate', ()
	{
		final json = {'type': 'split', 'axis': 'horizontal', 'first': {'type': 'leaf', 'id': 'a'}, 'second': {'type': 'boh'}};
		expect(PaneTree.fromJson(json), isA<PaneLeaf>());
		expect(PaneTree.fromJson('rotto'), isNull);
	});

	test('sessioni: JSON andata e ritorno', ()
	{
		final session = TermSession.create('negozio');
		final other = TermSession.create('blog');
		final state = SessionsState(sessions: [session, other], currentId: other.id);

		final restored = SessionsState.fromJson(state.toJson());
		expect(restored.toJson(), state.toJson());
		expect(restored.current!.name, 'blog');
		// "running" non si salva: all'avvio le sessioni sono ferme.
		expect(restored.running, isEmpty);
	});

	test('sessioni: dati rovinati', ()
	{
		expect(SessionsState.fromJson(null).sessions, isEmpty);
		final state = SessionsState.fromJson({'sessions': [{'name': 'x', 'windows': []}, 'boh']});
		expect(state.sessions, isEmpty);
	});

	test('impostazioni: JSON andata e ritorno', ()
	{
		const settings = AppSettings(
			preferredShellId: 'gitbash',
			customShells: [ShellInfo(id: 'custom-1', name: 'MSYS', executable: r'C:\msys64\usr\bin\bash.exe', arguments: ['--login'], isCustom: true)],
			startFolder: r'C:\progetti',
			startupMode: StartupMode.emptySession,
			launchAtStartup: true,
			confirmBeforeClosing: false,
			fontFamily: 'Consolas',
			fontSize: 16,
			copyOnSelect: false,
			runTarget: RunTarget.newWindow,
			sessionsSidebarCollapsed: true,
			trayHintShown: true,
		);
		final copy = AppSettings.fromJson(settings.toJson());
		expect(copy.toJson(), settings.toJson());
		expect(copy.customShells.single.isCustom, isTrue);
	});

	test('impostazioni: valori non validi prendono il default', ()
	{
		final settings = AppSettings.fromJson({'fontSize': 500, 'fontFamily': '', 'themeMode': 'boh', 'runTarget': 7});
		expect(settings.fontSize, AppSettings.maxFontSize);
		expect(settings.fontFamily, const AppSettings().fontFamily);
		expect(settings.themeMode, ThemeMode.dark);
		expect(settings.runTarget, RunTarget.newPane);
		expect(AppSettings.fromJson(null).trayHintShown, isFalse);
	});

	test('colore d\'accento: salvataggio e palette', ()
	{
		const settings = AppSettings(accentColor: 0xFF5B9DFF);
		expect(settings.toJson()['accentColor'], '#5B9DFF');
		expect(AppSettings.fromJson(settings.toJson()).accentColor, 0xFF5B9DFF);
		expect(AppSettings.fromJson({'accentColor': 'blu'}).accentColor, isNull);
		expect(const AppSettings().toJson()['accentColor'], isNull);

		// Accento chiaro: testo scuro sopra. Accento scuro: testo bianco.
		final light = AppPalette.dark.withAccent(const Color(0xFFFFD23F));
		expect(light.accent, const Color(0xFFFFD23F));
		expect(light.onAccent, AppPalette.dark.background);
		expect(light.termCursor, const Color(0xFFFFD23F));
		expect(AppPalette.dark.withAccent(const Color(0xFF3A2A8C)).onAccent, AppPalette.dark.textStrong);
		// Il verde predefinito restituisce la palette originale.
		expect(identical(AppPalette.dark.withAccent(AppPalette.defaultAccent), AppPalette.dark), isTrue);
	});

	test('argomenti con virgolette', ()
	{
		expect(Utils.splitArgs('--login  -c "echo ciao mondo" ""'), ['--login', '-c', 'echo ciao mondo', '']);
		expect(Utils.joinArgs(['--login', 'echo ciao']), '--login "echo ciao"');
		expect(Utils.splitArgs(''), isEmpty);
	});

	test('prompt: comando digitato', ()
	{
		expect(PromptParser.commandFromPrompt(r'PS C:\progetti> npm run dev'), 'npm run dev');
		expect(PromptParser.commandFromPrompt(r'C:\Windows>dir /s'), 'dir /s');
		expect(PromptParser.commandFromPrompt(r'$ git status'), 'git status');
		expect(PromptParser.commandFromPrompt(r'luca@pc:~/negozio$ ls -la'), 'ls -la');
		// Prompt vuoto o riga che non è un prompt (es. dentro un altro programma): niente.
		expect(PromptParser.commandFromPrompt(r'PS C:\progetti> '), isNull);
		expect(PromptParser.commandFromPrompt('Continue? [y/n] y'), isNull);
		expect(PromptParser.commandFromPrompt('>>> print(1)'), isNull);
	});

	test('ultimo comando: salvato nell\'albero e impostazione attiva di default', ()
	{
		const leaf = PaneLeaf('a', lastCommand: 'npm run dev');
		final restored = PaneTree.fromJson(PaneTree.toJson(leaf)) as PaneLeaf;
		expect(restored.lastCommand, 'npm run dev');
		expect(const AppSettings().rememberLastCommand, isTrue);
		expect(AppSettings.fromJson({'rememberLastCommand': false}).rememberLastCommand, isFalse);
	});

	test('prompt: cartella corrente', ()
	{
		expect(PromptParser.cwdFromPrompt(r'PS C:\progetti\negozio>', ''), r'C:\progetti\negozio');
		expect(PromptParser.cwdFromPrompt(r'C:\Windows\System32>', ''), r'C:\Windows\System32');
		expect(PromptParser.cwdFromPrompt(r'$', 'Alessio@MSI MINGW64 ~/Desktop/My World (master)'), '~/Desktop/My World');
		expect(PromptParser.cwdFromPrompt(r'$', 'Alessio@MSI MINGW64 ~/progetti'), '~/progetti');
		expect(PromptParser.cwdFromPrompt(r'luca@pc:~/negozio$', ''), '~/negozio');
		expect(PromptParser.cwdFromPrompt('npm run dev', ''), isNull);
		expect(PromptParser.looksLikePrompt(r'PS C:\x> '), isTrue);
		expect(PromptParser.looksLikePrompt('compilazione...'), isFalse);
	});

	test('cartella: conversione in percorso del sistema', ()
	{
		String? convert(String path, {String? home}) => PromptParser.toLocalPath(path, home: home, windows: true);
		expect(convert(r'C:\progetti'), r'C:\progetti');
		expect(convert('/c/Program Files'), r'C:\Program Files');
		expect(convert('/d'), r'D:\');
		expect(convert('/mnt/c/progetti'), r'C:\progetti');
		expect(convert('~/Desktop/My World', home: r'C:\Users\Luca'), r'C:\Users\Luca\Desktop\My World');
		expect(convert('~', home: r'C:\Users\Luca'), r'C:\Users\Luca');
		expect(PromptParser.toLocalPath('/tmp/prova', temp: r'C:\Temp', windows: true), r'C:\Temp\prova');
		expect(convert('/tmp/prova'), isNull);
		// Home di un'altra macchina (WSL, ssh) o cartelle interne: non utilizzabili.
		expect(convert('~/negozio'), isNull);
		expect(convert('/home/luca'), isNull);
		expect(PromptParser.toLocalPath('~/negozio', home: '/home/luca', windows: false), '/home/luca/negozio');
	});

	test('cartella: titolo di Git Bash', ()
	{
		expect(PromptParser.cwdFromTitle('MINGW64:/c/progetti (vecchi)'), Utils.isWindows ? r'C:\progetti (vecchi)' : '/c/progetti (vecchi)');
		expect(PromptParser.cwdFromTitle('luca@server: ~/negozio'), isNull);
		expect(PromptParser.cwdFromTitle(r'C:\WINDOWS\system32\cmd.exe'), isNull);
	});
}
