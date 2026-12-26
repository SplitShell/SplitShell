import 'package:flutter/material.dart';

import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/models/shell.models.dart';

/// Cosa aprire all'avvio dell'app.
enum StartupMode
{
	lastSessions('Last sessions'),
	emptySession('Empty session');

	final String label;

	const StartupMode(this.label);
}

/// Dove eseguire un comando salvato.
enum RunTarget
{
	activePane('Active pane'),
	newPane('New pane'),
	newWindow('New window');

	final String label;

	const RunTarget(this.label);
}

/// Impostazioni dell'app (salvate in settings.json).
class AppSettings
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	/// Shell usata per i nuovi pannelli (null = la prima trovata).
	final String? preferredShellId;
	final List<ShellInfo> customShells;

	/// Cartella iniziale dei nuovi pannelli (vuota = cartella utente).
	final String startFolder;

	final StartupMode startupMode;
	final bool launchAtStartup;
	final bool confirmBeforeClosing;

	/// Ricorda l'ultimo comando di ogni pannello e lo suggerisce alla riapertura.
	final bool rememberLastCommand;

	final String fontFamily;
	final double fontSize;
	final ThemeMode themeMode;
	final bool copyOnSelect;

	/// Ultima scelta di "Run in" nei comandi salvati.
	final RunTarget runTarget;

	/// Colonna delle sessioni chiusa.
	final bool sessionsSidebarCollapsed;

	/// Colonna delle raccolte (Saved commands) chiusa.
	final bool collectionsCollapsed;

	/// Il messaggio "SplitShell is still running" è già stato mostrato.
	final bool trayHintShown;

	/// Colore d'accento scelto dall'utente (ARGB). Null = verde predefinito.
	final int? accentColor;

	static const fontSizes = [12.0, 14.0, 16.0, 18.0];
	static const minFontSize = 9.0;
	static const maxFontSize = 28.0;

	const AppSettings({
		this.preferredShellId,
		this.customShells = const [],
		this.startFolder = '',
		this.startupMode = StartupMode.lastSessions,
		this.launchAtStartup = false,
		this.confirmBeforeClosing = true,
		this.rememberLastCommand = true,
		this.fontFamily = AppFonts.terminalDefault,
		this.fontSize = 14,
		this.themeMode = ThemeMode.dark,
		this.copyOnSelect = true,
		this.runTarget = RunTarget.newPane,
		this.sessionsSidebarCollapsed = false,
		this.collectionsCollapsed = false,
		this.trayHintShown = false,
		this.accentColor,
	});

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	/// [preferredShellId] è una funzione per poter impostare anche null.
	AppSettings copyWith({
		String? Function()? preferredShellId,
		List<ShellInfo>? customShells,
		String? startFolder,
		StartupMode? startupMode,
		bool? launchAtStartup,
		bool? confirmBeforeClosing,
		bool? rememberLastCommand,
		String? fontFamily,
		double? fontSize,
		ThemeMode? themeMode,
		bool? copyOnSelect,
		RunTarget? runTarget,
		bool? sessionsSidebarCollapsed,
		bool? collectionsCollapsed,
		bool? trayHintShown,
		int? Function()? accentColor,
	})
	{
		return AppSettings(
			preferredShellId: preferredShellId == null ? this.preferredShellId : preferredShellId(),
			customShells: customShells ?? this.customShells,
			startFolder: startFolder ?? this.startFolder,
			startupMode: startupMode ?? this.startupMode,
			launchAtStartup: launchAtStartup ?? this.launchAtStartup,
			confirmBeforeClosing: confirmBeforeClosing ?? this.confirmBeforeClosing,
			rememberLastCommand: rememberLastCommand ?? this.rememberLastCommand,
			fontFamily: fontFamily ?? this.fontFamily,
			fontSize: fontSize ?? this.fontSize,
			themeMode: themeMode ?? this.themeMode,
			copyOnSelect: copyOnSelect ?? this.copyOnSelect,
			runTarget: runTarget ?? this.runTarget,
			sessionsSidebarCollapsed: sessionsSidebarCollapsed ?? this.sessionsSidebarCollapsed,
			collectionsCollapsed: collectionsCollapsed ?? this.collectionsCollapsed,
			trayHintShown: trayHintShown ?? this.trayHintShown,
			accentColor: accentColor == null ? this.accentColor : accentColor(),
		);
	}

	Map<String, dynamic> toJson() => {
		'preferredShellId': preferredShellId,
		'customShells': [for (final s in customShells) s.toJson()],
		'startFolder': startFolder,
		'startupMode': startupMode.name,
		'launchAtStartup': launchAtStartup,
		'confirmBeforeClosing': confirmBeforeClosing,
		'rememberLastCommand': rememberLastCommand,
		'fontFamily': fontFamily,
		'fontSize': fontSize,
		'themeMode': themeMode.name,
		'copyOnSelect': copyOnSelect,
		'runTarget': runTarget.name,
		'sessionsSidebarCollapsed': sessionsSidebarCollapsed,
		'collectionsCollapsed': collectionsCollapsed,
		'trayHintShown': trayHintShown,
		'accentColor': accentColor == null ? null : _hex(accentColor!),
	};

	/// Legge da JSON; i valori mancanti o non validi prendono il default.
	static AppSettings fromJson(Object? json)
	{
		const d = AppSettings();
		if (json is! Map) return d;

		T pick<T>(String key, T fallback) => json[key] is T ? json[key] as T : fallback;
		E pickEnum<E extends Enum>(List<E> values, String key, E fallback) => values.where((v) => v.name == json[key]).firstOrNull ?? fallback;

		final rawShells = json['customShells'];
		final fontFamily = pick<String>('fontFamily', d.fontFamily);
		final fontSize = json['fontSize'] is num ? (json['fontSize'] as num).toDouble().clamp(minFontSize, maxFontSize) : d.fontSize;

		return AppSettings(
			preferredShellId: json['preferredShellId'] is String ? json['preferredShellId'] as String : null,
			customShells: rawShells is List ? rawShells.map(ShellInfo.fromJson).whereType<ShellInfo>().toList() : const [],
			startFolder: pick<String>('startFolder', d.startFolder),
			startupMode: pickEnum(StartupMode.values, 'startupMode', d.startupMode),
			launchAtStartup: pick<bool>('launchAtStartup', d.launchAtStartup),
			confirmBeforeClosing: pick<bool>('confirmBeforeClosing', d.confirmBeforeClosing),
			rememberLastCommand: pick<bool>('rememberLastCommand', d.rememberLastCommand),
			fontFamily: fontFamily.trim().isEmpty ? d.fontFamily : fontFamily,
			fontSize: fontSize,
			themeMode: pickEnum(ThemeMode.values, 'themeMode', d.themeMode),
			copyOnSelect: pick<bool>('copyOnSelect', d.copyOnSelect),
			runTarget: pickEnum(RunTarget.values, 'runTarget', d.runTarget),
			sessionsSidebarCollapsed: pick<bool>('sessionsSidebarCollapsed', d.sessionsSidebarCollapsed),
			collectionsCollapsed: pick<bool>('collectionsCollapsed', d.collectionsCollapsed),
			trayHintShown: pick<bool>('trayHintShown', d.trayHintShown),
			accentColor: _parseHex(json['accentColor']),
		);
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	/// Colore ARGB -> `#RRGGBB`.
	static String _hex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

	/// `#RRGGBB` (o `RRGGBB`) -> colore ARGB opaco. Null se non valido.
	static int? _parseHex(Object? value)
	{
		if (value is! String) return null;
		final hex = value.trim().replaceFirst('#', '');
		if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
		return 0xFF000000 | int.parse(hex, radix: 16);
	}

	/// Versione pubblica di [_parseHex], per il campo nelle impostazioni.
	static int? parseHex(String value) => _parseHex(value);

	/// Versione pubblica di [_hex].
	static String hex(int argb) => _hex(argb);
}
