import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/models/settings.models.dart';
import 'package:splitshell/services/startup.services.dart';
import 'package:splitshell/services/storage.services.dart';

/// Impostazioni lette all'avvio (in main, prima di aprire la finestra).
final initialSettingsProvider = Provider<AppSettings>((ref) => const AppSettings());

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Impostazioni correnti. Ogni modifica viene salvata subito.
class SettingsController extends Notifier<AppSettings>
{
	static const fileName = 'settings.json';

	@override
	AppSettings build() => ref.read(initialSettingsProvider);

	/// Legge le impostazioni dal file (usato in main).
	static Future<AppSettings> load(StorageService storage) async => AppSettings.fromJson(await storage.readJson(fileName));

	Future<void> update(AppSettings Function(AppSettings current) change) async
	{
		state = change(state);
		await ref.read(storageServiceProvider).writeJson(fileName, state.toJson());
	}

	/// Attiva o disattiva l'avvio automatico con il sistema (sistema + impostazione).
	Future<void> setLaunchAtStartup(bool enabled) async
	{
		await StartupService.apply(enabled);
		await update((s) => s.copyWith(launchAtStartup: enabled));
	}
}
