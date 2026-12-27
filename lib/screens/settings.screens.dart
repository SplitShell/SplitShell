import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/controllers/shells.controllers.dart';
import 'package:splitshell/models/settings.models.dart';
import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/services/storage.services.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/palette.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/choice_field.widgets.dart';
import 'package:splitshell/widgets/controls.widgets.dart';
import 'package:splitshell/widgets/shell_dialog.widgets.dart';

enum _Category
{
	shell('Shell'),
	startup('Sessions and startup'),
	shortcuts('Shortcuts'),
	appearance('Appearance');

	final String label;

	const _Category(this.label);
}

/// Sezione "Settings". Ogni modifica viene applicata e salvata subito.
class SettingsScreen extends ConsumerStatefulWidget
{
	const SettingsScreen({super.key});

	@override
	ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	static final _fontSuggestions = [
		'JetBrains Mono',
		if (Utils.isLinux) ...[
			'DejaVu Sans Mono',
			'Ubuntu Mono',
			'Liberation Mono',
			'Noto Sans Mono',
			'Fira Code',
		]
		else ...[
			'Cascadia Mono',
			'Cascadia Code',
			'Consolas',
			'Lucida Console',
			'Courier New',
		],
	];

	static final _systemName = Utils.isWindows ? 'Windows' : 'system';
	static final _startupLabel = Utils.isWindows ? 'Start with Windows' : 'Start at login';

	static const _shortcuts = [
		('Ctrl+B', 'Prefix', 'Press it before the tmux-style shortcuts'),
		('Prefix  %', 'Split right', 'New pane next to the active one'),
		('Prefix  "', 'Split down', 'New pane below the active one'),
		('Prefix  c', 'New window', 'In the current session'),
		('Prefix  x', 'Close pane', 'Stops its shell'),
		('Prefix  n / p', 'Next / previous window', 'Also Prefix + window number'),
		('Prefix  w', 'Go to window', 'Every session and window, with a live preview'),
		('Prefix  arrows', 'Move between panes', 'Also Alt + arrows'),
		('Prefix  d', 'Detach', 'Hides the window, sessions keep running'),
		('Prefix  r', 'Insert last command', 'The one suggested in the pane header after reopening (click it too)'),
		('F11 / Prefix  f', 'Focus mode', 'Only the terminals. Move the mouse to the bottom edge to show the windows'),
		('Ctrl+K', 'Insert saved command', 'In the active pane, without running it'),
		('Ctrl+Shift+E / O', 'Split right / down', 'Without the prefix'),
		('Ctrl+Shift+W', 'Close pane', 'Without the prefix'),
		('Ctrl+Shift+C / Ctrl+V', 'Copy / paste', 'Right click also copies the selection or pastes'),
	];

	_Category _category = _Category.shell;
	late final TextEditingController _font;
	late final TextEditingController _startFolder;
	late final TextEditingController _accentHex;
	String? _dataFolder;

	SettingsController get _settings => ref.read(settingsProvider.notifier);

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void initState()
	{
		super.initState();
		final settings = ref.read(settingsProvider);
		_font = TextEditingController(text: settings.fontFamily);
		_startFolder = TextEditingController(text: settings.startFolder);
		_accentHex = TextEditingController(text: AppSettings.hex(settings.accentColor ?? AppPalette.defaultAccent.toARGB32()));
		ref.read(storageServiceProvider).pathOf('').then((path)
		{
			if (mounted) setState(() => _dataFolder = path.replaceAll(RegExp(r'[\\/]$'), ''));
		});
	}

	@override
	void dispose()
	{
		_font.dispose();
		_startFolder.dispose();
		_accentHex.dispose();
		super.dispose();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	void _setFont(String value)
	{
		final font = value.trim();
		if (font.isEmpty) return;
		_settings.update((s) => s.copyWith(fontFamily: font));
	}

	Future<void> _browseStartFolder() async
	{
		final current = _startFolder.text.trim();
		final folder = await getDirectoryPath(initialDirectory: current.isEmpty ? Utils.homeDirectory : current, confirmButtonText: 'Select');
		if (folder == null) return;
		_startFolder.text = folder;
		await _settings.update((s) => s.copyWith(startFolder: folder));
	}

	Future<void> _addShell() async
	{
		final shell = await showShellDialog(context);
		if (shell == null) return;
		await _settings.update((s) => s.copyWith(customShells: [...s.customShells, shell]));
	}

	Future<void> _removeShell(ShellInfo shell) async
	{
		await _settings.update((s) => s.copyWith(
			customShells: s.customShells.where((c) => c.id != shell.id).toList(),
			preferredShellId: s.preferredShellId == shell.id ? () => null : null,
		));
	}

	/// Imposta il colore d'accento. Null (o il verde predefinito) = predefinito.
	void _setAccent(int? argb, {bool updateField = true})
	{
		final isDefault = argb == null || argb == AppPalette.defaultAccent.toARGB32();
		_settings.update((s) => s.copyWith(accentColor: () => isDefault ? null : argb));
		if (updateField) _accentHex.text = AppSettings.hex(argb ?? AppPalette.defaultAccent.toARGB32());
	}

	Future<void> _openDataFolder() async
	{
		final folder = _dataFolder;
		if (folder == null) return;
		final command = Utils.isWindows ? 'explorer' : (Utils.isMacOS ? 'open' : 'xdg-open');
		await Process.run(command, [folder]);
	}

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		final settings = ref.watch(settingsProvider);

		return Padding(
			padding: const EdgeInsets.fromLTRB(AppMetrics.pagePadding, 0, AppMetrics.pagePadding, AppMetrics.pagePadding),
			child: Row(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					SizedBox(
						width: AppMetrics.settingsCategoriesWidth,
						child: Column(
							crossAxisAlignment: CrossAxisAlignment.stretch,
							children: [
								const ColumnTitle('Settings'),
								for (final c in _Category.values)
									Padding(
										padding: const EdgeInsets.only(bottom: AppMetrics.space2),
										child: NavItem(label: c.label, selected: c == _category, onTap: () => setState(() => _category = c)),
									),
							],
						),
					),
					const SizedBox(width: AppMetrics.space12),
					Expanded(
						child: Container(
							decoration: BoxDecoration(color: p.surface, borderRadius: AppMetrics.borderRadiusOuter),
							clipBehavior: Clip.antiAlias,
							child: SingleChildScrollView(
								child: Align(
									alignment: Alignment.topLeft,
									child: ConstrainedBox(
										constraints: const BoxConstraints(maxWidth: AppMetrics.settingsContentMaxWidth),
										child: Padding(
											padding: const EdgeInsets.fromLTRB(AppMetrics.space32, AppMetrics.space26, AppMetrics.space32, 36),
											child: switch (_category)
											{
												_Category.shell => _shellCategory(context, settings),
												_Category.startup => _startupCategory(context, settings),
												_Category.shortcuts => _shortcutsCategory(context),
												_Category.appearance => _appearanceCategory(context, settings),
											},
										),
									),
								),
							),
						),
					),
				],
			),
		);
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- UI-SECTIONS ---------- //
	// --------------------------------- //
	// --------------------------------- //

	Widget _shellCategory(BuildContext context, AppSettings settings)
	{
		final p = context.palette;
		final shells = ref.watch(shellsProvider);
		final current = ref.watch(defaultShellProvider);

		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				_title(context, 'Default shell'),
				const SizedBox(height: AppMetrics.space12),
				Text(
					'Opens in every new pane. You can always pick another one for a single pane.',
					style: AppText.bodyLight.copyWith(color: p.textSoft),
				),
				const SizedBox(height: AppMetrics.space12),
				for (final shell in shells) ...[
					_shellRow(context, shell, shell.id == current?.id),
					const SizedBox(height: AppMetrics.space6),
				],
				const SizedBox(height: AppMetrics.space6),
				Align(
					alignment: Alignment.centerLeft,
					child: AppButton(label: 'Add another shell', onPressed: _addShell, height: AppMetrics.fieldHeightSmall),
				),
				const SizedBox(height: 30),
				Text('Start folder', style: AppText.title.copyWith(color: p.text)),
				const SizedBox(height: 7),
				Row(
					children: [
						ConstrainedBox(
							constraints: const BoxConstraints(maxWidth: 440),
							child: SizedBox(
								width: 440,
								child: TextField(
									controller: _startFolder,
									style: AppText.code.copyWith(color: p.text, fontSize: 14),
									decoration: InputDecoration(hintText: Utils.homeDirectory ?? 'Your home folder'),
									onChanged: (v) => _settings.update((s) => s.copyWith(startFolder: v.trim())),
								),
							),
						),
						const SizedBox(width: AppMetrics.space8),
						AppButton(label: 'Browse', onPressed: _browseStartFolder, height: AppMetrics.fieldHeight),
					],
				),
			],
		);
	}

	Widget _shellRow(BuildContext context, ShellInfo shell, bool selected)
	{
		final p = context.palette;
		final path = [shell.executable, if (shell.arguments.isNotEmpty) Utils.joinArgs(shell.arguments)].join('  ');

		return Material(
			color: selected ? p.accentSoft : Colors.transparent,
			shape: RoundedRectangleBorder(
				borderRadius: AppMetrics.borderRadiusGroup,
				side: BorderSide(color: selected ? p.accent : p.borderSoft),
			),
			clipBehavior: Clip.antiAlias,
			child: InkWell(
				onTap: () => _settings.update((s) => s.copyWith(preferredShellId: () => shell.id)),
				child: ConstrainedBox(
					constraints: const BoxConstraints(minHeight: AppMetrics.choiceRowHeight),
					child: Padding(
						padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space16),
						child: Row(
							children: [
								RadioDot(selected: selected),
								const SizedBox(width: AppMetrics.space14),
								SizedBox(width: 170, child: Text(shell.name, style: AppText.body.copyWith(color: p.text))),
								Expanded(
									child: Text(path, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.mono(AppTextSize.small).copyWith(color: p.textSoft)),
								),
								if (shell.isCustom)
									AppIconButton(icon: Icons.delete_outline, tooltip: 'Remove', onPressed: () => _removeShell(shell)),
							],
						),
					),
				),
			),
		);
	}

	Widget _startupCategory(BuildContext context, AppSettings settings)
	{
		final p = context.palette;
		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				_title(context, _Category.startup.label),
				const SizedBox(height: AppMetrics.space10),
				_row(context, 'On open', 'What you find when you start SplitShell', SegmentedToggle<StartupMode>(
					options: [for (final m in StartupMode.values) (m, m.label)],
					selected: settings.startupMode,
					onChanged: (m) => _settings.update((s) => s.copyWith(startupMode: m)),
				)),
				_row(context, _startupLabel, 'SplitShell starts in the notification area', AppSwitch(
					value: settings.launchAtStartup,
					semanticLabel: _startupLabel,
					onChanged: _settings.setLaunchAtStartup,
				)),
				_row(context, 'Confirm before quitting', 'Only if a command is running in a pane', AppSwitch(
					value: settings.confirmBeforeClosing,
					semanticLabel: 'Confirm before quitting',
					onChanged: (v) => _settings.update((s) => s.copyWith(confirmBeforeClosing: v)),
				)),
				_row(context, 'Remember last command', 'Suggests the last command of each pane when you reopen SplitShell. Turning it off deletes the saved ones', AppSwitch(
					value: settings.rememberLastCommand,
					semanticLabel: 'Remember last command',
					onChanged: (v) => _settings.update((s) => s.copyWith(rememberLastCommand: v)),
				)),
				_row(
					context,
					'Data folder',
					_dataFolder ?? '...',
					AppButton(label: 'Open folder', onPressed: _openDataFolder, height: AppMetrics.fieldHeightSmall),
					noteStyle: AppText.mono(AppTextSize.small).copyWith(color: p.textSoft),
				),
			],
		);
	}

	Widget _shortcutsCategory(BuildContext context)
	{
		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				_title(context, _Category.shortcuts.label),
				const SizedBox(height: AppMetrics.space10),
				for (final (keys, name, note) in _shortcuts) _row(context, name, note, KeyBadge(keys)),
			],
		);
	}

	Widget _appearanceCategory(BuildContext context, AppSettings settings)
	{
		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				_title(context, _Category.appearance.label),
				const SizedBox(height: AppMetrics.space10),
				_row(context, 'Theme', 'Interface colors', SegmentedToggle<ThemeMode>(
					options: [(ThemeMode.dark, 'Dark'), (ThemeMode.light, 'Light'), (ThemeMode.system, 'Like $_systemName')],
					selected: settings.themeMode,
					onChanged: (m) => _settings.update((s) => s.copyWith(themeMode: m)),
				)),
				_row(context, 'Accent color', 'Buttons, selection, active pane and cursor', _accentPicker(context, settings)),
				_row(context, 'Text size', 'In the terminals', SegmentedToggle<double>(
					options: [for (final size in AppSettings.fontSizes) (size, size.round().toString())],
					selected: settings.fontSize,
					onChanged: (v) => _settings.update((s) => s.copyWith(fontSize: v)),
				)),
				_row(context, 'Font', 'Used in the terminals', SizedBox(
					width: 240,
					child: ChoiceField(controller: _font, choices: _fontSuggestions, onChanged: _setFont),
				)),
				_row(context, 'Copy on select', 'Selected text goes straight to the clipboard', AppSwitch(
					value: settings.copyOnSelect,
					semanticLabel: 'Copy on select',
					onChanged: (v) => _settings.update((s) => s.copyWith(copyOnSelect: v)),
				)),
			],
		);
	}

	/// Colori proposti + campo esadecimale + ripristino del verde predefinito.
	Widget _accentPicker(BuildContext context, AppSettings settings)
	{
		final p = context.palette;
		final current = settings.accentColor ?? AppPalette.defaultAccent.toARGB32();
		final isDefault = settings.accentColor == null;

		return Row(
			mainAxisSize: MainAxisSize.min,
			children: [
				for (final color in AppPalette.accentPresets) ...[
					Tooltip(
						message: AppSettings.hex(color.toARGB32()),
						child: InkWell(
							onTap: () => _setAccent(color.toARGB32()),
							customBorder: const CircleBorder(),
							child: Container(
								width: AppMetrics.colorSwatchSize,
								height: AppMetrics.colorSwatchSize,
								decoration: BoxDecoration(
									color: color,
									shape: BoxShape.circle,
									border: Border.all(color: color.toARGB32() == current ? p.textStrong : Colors.transparent, width: 2),
								),
							),
						),
					),
					const SizedBox(width: AppMetrics.space6),
				],
				const SizedBox(width: AppMetrics.space6),
				SizedBox(
					width: AppMetrics.hexFieldWidth,
					child: TextField(
						controller: _accentHex,
						style: AppText.code.copyWith(color: p.text),
						decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: AppMetrics.space10, vertical: AppMetrics.space10)),
						onChanged: (v)
						{
							final value = AppSettings.parseHex(v);
							if (value != null) _setAccent(value, updateField: false);
						},
					),
				),
				const SizedBox(width: AppMetrics.space4),
				AppIconButton(
					icon: Icons.restart_alt,
					tooltip: 'Reset to the default green',
					onPressed: isDefault ? null : () => _setAccent(null),
				),
			],
		);
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	Widget _title(BuildContext context, String text) => Text(text, style: AppText.section.copyWith(color: context.palette.text));

	/// Riga di impostazione: nome + nota a sinistra, controllo a destra.
	Widget _row(BuildContext context, String name, String note, Widget control, {TextStyle? noteStyle})
	{
		final p = context.palette;
		return Container(
			padding: const EdgeInsets.symmetric(vertical: AppMetrics.space16),
			decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.surfaceHigh))),
			child: Row(
				children: [
					Expanded(
						child: Column(
							crossAxisAlignment: CrossAxisAlignment.start,
							children: [
								Text(name, style: AppText.body.copyWith(color: p.text)),
								const SizedBox(height: 3),
								Text(note, style: noteStyle ?? AppText.ui(14, weight: FontWeight.w500).copyWith(color: p.textSoft)),
							],
						),
					),
					const SizedBox(width: AppMetrics.space24),
					control,
				],
			),
		);
	}
}
