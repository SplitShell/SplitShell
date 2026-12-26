import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/services/shells.services.dart';
import 'package:splitshell/controllers/settings.controllers.dart';

/// Shell trovate sul sistema (rilevate una volta all'avvio).
final detectedShellsProvider = Provider<List<ShellInfo>>((ref) => ShellsService.detect());

/// Tutte le shell disponibili: rilevate + aggiunte a mano nelle impostazioni.
final shellsProvider = Provider<List<ShellInfo>>((ref)
{
	final custom = ref.watch(settingsProvider.select((s) => s.customShells));
	return [...ref.watch(detectedShellsProvider), ...custom];
});

/// Shell per i nuovi terminali: la preferita nelle impostazioni, altrimenti la prima trovata.
final defaultShellProvider = Provider<ShellInfo?>((ref)
{
	final shells = ref.watch(shellsProvider);
	final preferredId = ref.watch(settingsProvider.select((s) => s.preferredShellId));
	return shells.where((s) => s.id == preferredId).firstOrNull ?? shells.firstOrNull;
});

/// Shell con l'id indicato, o null.
ShellInfo? findShell(List<ShellInfo> shells, String? id) => id == null ? null : shells.where((s) => s.id == id).firstOrNull;
