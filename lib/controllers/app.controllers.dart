import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/router/routes.router.dart';
import 'package:splitshell/services/single_instance.services.dart';
import 'package:splitshell/services/tray.services.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/services/window.services.dart';
import 'package:splitshell/widgets/dialogs.widgets.dart';
import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';

final appLifecycleProvider = Provider<AppLifecycle>(AppLifecycle.new);

/// Ciclo di vita dell'app: la X nasconde la finestra, l'uscita vera passa dal menu
/// dell'icona nell'area di notifica.
class AppLifecycle
{
	final Ref ref;
	bool _quitting = false;

	AppLifecycle(this.ref);

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	/// Collega finestra, icona e istanza unica a questo controller.
	void attach()
	{
		AppWindow.onCloseRequested = onCloseRequested;
		SingleInstance.onActivate = show;
		SingleInstance.onQuit = quit;
		AppTray.init(onOpen: show, onExit: quit, onSession: openSession);
		updateTrayMenu();
	}

	void show() => AppWindow.show();

	/// X della finestra: la nasconde. La primissima volta spiega dove è finita l'app.
	Future<void> onCloseRequested() async
	{
		final settings = ref.read(settingsProvider);
		if (!settings.trayHintShown)
		{
			final context = navigatorKey.currentContext;
			if (context != null && context.mounted)
			{
				await showInfoDialog(
					context,
					title: 'SplitShell keeps running',
					message: 'Your sessions stay open in the notification area. '
						'To quit for real, right-click the SplitShell icon there and choose Exit.'
						// Alcuni desktop Linux (es. GNOME senza estensioni) non mostrano l'icona.
						'${Utils.isLinux ? '\n\nNo icon there? Launch SplitShell again to bring the window back, or run "splitshell --quit" to quit.' : ''}',
					buttonLabel: 'Got it',
				);
			}
			await ref.read(settingsProvider.notifier).update((s) => s.copyWith(trayHintShown: true));
		}
		await ref.read(sessionsProvider.notifier).saveNow();
		AppWindow.hide();
	}

	/// Apre la finestra su una sessione (dal menu dell'icona).
	void openSession(String sessionId)
	{
		ref.read(sessionsProvider.notifier).selectSession(sessionId);
		ref.read(sectionProvider.notifier).go(AppSection.sessions);
		show();
	}

	/// Chiude davvero l'app (voce "Exit"). Se un comando è in corso chiede conferma.
	Future<void> quit() async
	{
		if (_quitting) return;
		final sessions = ref.read(sessionsProvider.notifier);

		if (ref.read(settingsProvider).confirmBeforeClosing)
		{
			final busy = sessions.busyPanes();
			if (busy.isNotEmpty)
			{
				show();
				final context = navigatorKey.currentContext;
				if (context == null || !context.mounted) return;
				final confirmed = await showConfirmDialog(
					context,
					title: 'Quit SplitShell?',
					message: busy.length == 1
						? 'A command is still running in one pane. Quitting will stop it.'
						: 'Commands are still running in ${busy.length} panes. Quitting will stop them.',
					confirmLabel: 'Quit',
					danger: true,
				);
				if (!confirmed) return;
			}
		}

		_quitting = true;
		await sessions.saveNow();
		AppTray.dispose();
		await SingleInstance.release();
		AppWindow.quit();
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	/// Aggiorna l'elenco delle sessioni nel menu dell'icona.
	void updateTrayMenu()
	{
		final sessions = ref.read(sessionsProvider).sessions;
		AppTray.setSessions([for (final s in sessions) (s.id, s.name)]);
	}
}
