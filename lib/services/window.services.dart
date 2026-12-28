import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import 'package:splitshell/theme/metrics.theme.dart';

/// Finestra principale: barra del titolo nascosta, X che nasconde invece di chiudere.
/// Se non inizializzata (es. nei test) tutti i metodi non fanno niente.
class AppWindow
{
	AppWindow._();

	static Window? _window;
	static bool _allowClose = false;

	/// Limite della cache grafica (Flutter ne userebbe più di 50 MB).
	/// Vale solo per Skia (vedi windows/runner/main.cpp): con altri motori grafici non ha effetto.
	static const _graphicsCacheBytes = 16 * 1024 * 1024;

	/// Chiamato quando l'utente chiude la finestra (X, Alt+F4).
	static VoidCallback? onCloseRequested;

	/// La finestra è ingrandita (per l'icona del pulsante).
	static final maximized = ValueNotifier<bool>(false);

	static bool get isReady => _window != null;

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	static Future<void> init() async
	{
		final window = WindowManager.instance.getCurrent();
		if (window == null) return;
		_window = window;
		SystemChannels.skia.invokeMethod<void>('Skia.setResourceCacheMaxBytes', _graphicsCacheBytes).ignore();

		window.title = 'SplitShell';
		// Su Linux la cornice è già tolta dal runner (linux/runner/my_application.cc).
		if (!Platform.isLinux) window.titleBarStyle = TitleBarStyle.hidden;
		window.minimumSize = AppMetrics.minWindowSize.toNative();
		window.setSize(AppMetrics.defaultWindowSize.toNative(), false);
		// Su Linux la centra il runner: qui la finestra non è ancora sullo schermo e finirebbe nell'angolo.
		if (!Platform.isLinux) window.center();
		maximized.value = window.isMaximized;

		window.addListener((event)
		{
			switch (event)
			{
				case WindowCloseRequestedEvent():
					if (_allowClose) return;
					event.request.cancel();
					onCloseRequested?.call();
				case WindowMaximizedEvent():
					maximized.value = true;
				case WindowRestoredEvent():
					maximized.value = window.isMaximized;
				case WindowResizedEvent():
					maximized.value = window.isMaximized;
				default:
					break;
			}
		});
	}

	static void show()
	{
		final window = _window;
		if (window == null) return;
		if (window.isMinimized) window.restore();
		window.show();
		window.focus();
	}

	static void hide() => _window?.hide();

	static void minimize() => _window?.minimize();

	static void toggleMaximize()
	{
		final window = _window;
		if (window == null) return;
		if (window.isMaximized)
		{
			window.unmaximize();
		}
		else
		{
			window.maximize();
		}
		maximized.value = window.isMaximized;
	}

	static bool get isVisible => _window?.isVisible ?? true;

	/// Chiude davvero l'app.
	static void quit()
	{
		_allowClose = true;
		final window = _window;
		if (window == null) exit(0);
		if (Platform.isLinux)
		{
			// Chiudere la finestra mentre Flutter sta disegnando (es. un'animazione) manda in crash il driver grafico:
			// si nasconde e si termina subito il processo. I dati a questo punto sono già salvati.
			window.hide();
			DynamicLibrary.process().lookupFunction<Void Function(Int32), void Function(int)>('_exit')(0);
		}
		window.close();
		// Se la chiusura non termina il processo, lo si chiude a mano.
		Timer(const Duration(seconds: 2), () => exit(0));
	}
}
