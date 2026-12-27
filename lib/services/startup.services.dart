import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:launch_at_startup/launch_at_startup.dart';

/// Avvio automatico con il sistema. L'app parte nascosta nell'area di notifica.
class StartupService
{
	StartupService._();

	/// Argomento passato all'avvio automatico: la finestra resta nascosta.
	static const hiddenArg = '--hidden';

	static bool _ready = false;

	/// Nome della voce di avvio usato prima del cambio di nome dell'app.
	static const _legacyName = 'CmdHelper';

	static void _setup()
	{
		if (_ready) return;
		// Su Linux il percorso finisce in un file .desktop: senza virgolette gli spazi lo spezzano.
		final path = Platform.isLinux ? '"${Platform.resolvedExecutable}"' : Platform.resolvedExecutable;
		launchAtStartup.setup(appName: 'SplitShell', appPath: path, args: const [hiddenArg]);
		_ready = true;
	}

	/// Cambio di nome: toglie la vecchia voce "CmdHelper" (punterebbe a un exe che non c'è più)
	/// e, se l'avvio automatico era attivo, lo riattiva con il nome e il percorso nuovi.
	static Future<void> migrateLegacy(bool enabled) async
	{
		if (!Platform.isWindows) return;
		try
		{
			launchAtStartup.setup(appName: _legacyName, appPath: Platform.resolvedExecutable);
			await launchAtStartup.disable();
		}
		catch (e)
		{
			debugPrint('Legacy startup entry not removed: $e');
		}
		finally
		{
			_ready = false;
		}
		if (enabled) await apply(true);
	}

	static Future<void> apply(bool enabled) async
	{
		try
		{
			_setup();
			if (enabled)
			{
				await launchAtStartup.enable();
			}
			else
			{
				await launchAtStartup.disable();
			}
		}
		catch (e)
		{
			debugPrint('Launch at startup not available: $e');
		}
	}
}
