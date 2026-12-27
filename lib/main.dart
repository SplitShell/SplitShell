import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/router/routes.router.dart';
import 'package:splitshell/services/single_instance.services.dart';
import 'package:splitshell/services/startup.services.dart';
import 'package:splitshell/services/storage.services.dart';
import 'package:splitshell/services/window.services.dart';
import 'package:splitshell/theme/app.theme.dart';

Future<void> main(List<String> args) async
{
	WidgetsFlutterBinding.ensureInitialized();

	// Chiude l'istanza aperta (menu dell'app su Linux, dove l'icona di notifica può mancare).
	if (args.contains('--quit'))
	{
		await SingleInstance.requestQuit();
		exit(0);
	}

	// Una sola istanza: se SplitShell è già aperto, lo si mostra e questa si chiude.
	if (!await SingleInstance.acquire()) exit(0);

	_registerFontLicenses();
	await AppWindow.init();

	// Prima versione con il nuovo nome: si recuperano i dati di CmdHelper.
	await StorageService.migrateLegacyData();

	// Impostazioni e sessioni vanno lette prima di aprire i pannelli.
	final storage = StorageService();
	final settings = await SettingsController.load(storage);
	await StartupService.migrateLegacy(settings.launchAtStartup);
	final sessions = await storage.readJson(SessionsController.fileName);

	runApp(ProviderScope(
		overrides: [
			storageServiceProvider.overrideWithValue(storage),
			initialSettingsProvider.overrideWithValue(settings),
			initialSessionsProvider.overrideWithValue(sessions),
		],
		child: const SplitShellApp(),
	));
}

/// Licenze dei font inclusi (visibili nella pagina delle licenze di Flutter).
void _registerFontLicenses()
{
	LicenseRegistry.addLicense(() async*
	{
		for (final (font, file) in const [('Quicksand', 'Quicksand-OFL.txt'), ('JetBrains Mono', 'JetBrainsMono-OFL.txt')])
		{
			final text = await rootBundle.loadString('assets/fonts/$file');
			yield LicenseEntryWithLineBreaks([font], text);
		}
	});
}

class SplitShellApp extends ConsumerWidget
{
	const SplitShellApp({super.key});

	@override
	Widget build(BuildContext context, WidgetRef ref)
	{
		final accent = ref.watch(settingsProvider.select((s) => s.accentColor));
		final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
		final accentColor = accent == null ? null : Color(accent);

		return MaterialApp(
			title: 'SplitShell',
			debugShowCheckedModeBanner: false,
			navigatorKey: navigatorKey,
			// ThemeMode.system segue il tema del sistema.
			themeMode: themeMode,
			theme: AppTheme.light(accent: accentColor),
			darkTheme: AppTheme.dark(accent: accentColor),
			initialRoute: AppRoutes.home,
			onGenerateRoute: AppRoutes.onGenerateRoute,
		);
	}
}
