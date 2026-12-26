import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/commands.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/controllers/shells.controllers.dart';
import 'package:splitshell/models/command.models.dart';
import 'package:splitshell/services/command_filter.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/command_editor.widgets.dart';
import 'package:splitshell/widgets/command_list.widgets.dart';
import 'package:splitshell/widgets/command_runner.widgets.dart';
import 'package:splitshell/widgets/controls.widgets.dart';
import 'package:splitshell/widgets/dialogs.widgets.dart';

enum _Mode { use, edit }

/// Sezione "Saved commands": raccolte, elenco e dettaglio (Use / Edit).
class CommandsScreen extends ConsumerStatefulWidget
{
	const CommandsScreen({super.key});

	@override
	ConsumerState<CommandsScreen> createState() => _CommandsScreenState();
}

class _CommandsScreenState extends ConsumerState<CommandsScreen>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	final _search = TextEditingController();
	String _collection = CollectionsColumn.all;
	String? _selectedId;
	_Mode _mode = _Mode.use;

	/// Bozza in modifica (null = nessuna modifica in corso).
	SavedCommand? _draft;
	bool _isNew = false;

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void dispose()
	{
		_search.dispose();
		super.dispose();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	SavedCommand? _saved(List<SavedCommand> commands) => commands.where((c) => c.id == _selectedId).firstOrNull;

	bool _isDirty(List<SavedCommand> commands)
	{
		final draft = _draft;
		if (draft == null) return false;
		return _isNew || draft != _saved(commands);
	}

	/// Chiede conferma se ci sono modifiche non salvate. True = si può proseguire.
	Future<bool> _confirmDiscard() async
	{
		final commands = ref.read(commandsProvider).value ?? const [];
		if (!_isDirty(commands)) return true;
		return showConfirmDialog(
			context,
			title: 'Discard changes?',
			message: 'The changes to "${_draft!.name}" have not been saved.',
			confirmLabel: 'Discard',
			danger: true,
		);
	}

	Future<void> _select(SavedCommand command) async
	{
		if (command.id == _selectedId) return;
		if (!await _confirmDiscard()) return;
		setState(()
		{
			_selectedId = command.id;
			_draft = null;
			_isNew = false;
			_mode = _Mode.use;
		});
	}

	Future<void> _new() async
	{
		if (!await _confirmDiscard()) return;
		final draft = SavedCommand.blank(category: _collection == CollectionsColumn.all || _collection == SavedCommand.noCategory ? '' : _collection);
		setState(()
		{
			_draft = draft;
			_isNew = true;
			_selectedId = draft.id;
			_mode = _Mode.edit;
		});
	}

	Future<void> _setMode(_Mode mode, SavedCommand? saved) async
	{
		if (mode == _mode) return;
		if (mode == _Mode.use)
		{
			if (_isNew || !await _confirmDiscard()) return;
			setState(()
			{
				_draft = null;
				_mode = _Mode.use;
			});
			return;
		}
		setState(()
		{
			_draft = saved;
			_mode = _Mode.edit;
		});
	}

	Future<void> _save() async
	{
		final draft = _draft;
		if (draft == null) return;
		await ref.read(commandsProvider.notifier).save(draft.copyWith(name: draft.name.trim().isEmpty ? 'Untitled' : draft.name.trim()));
		if (!mounted) return;
		setState(()
		{
			_draft = null;
			_isNew = false;
			_mode = _Mode.use;
		});
	}

	Future<void> _delete() async
	{
		final draft = _draft;
		if (draft == null) return;
		if (_isNew)
		{
			setState(()
			{
				_draft = null;
				_isNew = false;
				_selectedId = null;
				_mode = _Mode.use;
			});
			return;
		}

		final confirmed = await showConfirmDialog(
			context,
			title: 'Delete command?',
			message: '"${draft.name}" will be deleted.',
			confirmLabel: 'Delete',
			danger: true,
		);
		if (!confirmed) return;
		await ref.read(commandsProvider.notifier).delete(draft.id);
		if (!mounted) return;
		setState(()
		{
			_draft = null;
			_selectedId = null;
			_mode = _Mode.use;
		});
	}

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		final commands = ref.watch(commandsProvider).value ?? const <SavedCommand>[];
		final visible = CommandFilter.search(commands, _search.text)
			.where((c) => _collection == CollectionsColumn.all || c.categoryLabel == _collection)
			.toList()
			..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

		// Nuovo comando non ancora salvato: compare in cima all'elenco.
		final listed = _isNew && _draft != null ? [_draft!, ...visible] : visible;
		final saved = _saved(commands);
		_selectedId ??= listed.firstOrNull?.id;
		final current = _draft ?? saved ?? (listed.isEmpty ? null : listed.first);
		final collapsed = ref.watch(settingsProvider.select((s) => s.collectionsCollapsed));

		return Padding(
			padding: const EdgeInsets.fromLTRB(AppMetrics.pagePadding, 0, AppMetrics.pagePadding, AppMetrics.pagePadding),
			child: LayoutBuilder(builder: (context, constraints)
			{
				// Elenco: circa il 42% dello spazio, tra 300 e 420 px (come nel mockup).
				final columns = collapsed ? 0 : AppMetrics.collectionsWidth + AppMetrics.space12;
				final free = constraints.maxWidth - columns - AppMetrics.space12;
				final listWidth = (free * 0.42).clamp(AppMetrics.commandListMinWidth, AppMetrics.commandListWidth);

				return Row(
					crossAxisAlignment: CrossAxisAlignment.stretch,
					children: [
						if (!collapsed) ...[
							SizedBox(
								width: AppMetrics.collectionsWidth,
								child: CollectionsColumn(
									commands: commands,
									selected: _collection,
									onSelected: (c) => setState(() => _collection = c),
								),
							),
							const SizedBox(width: AppMetrics.space12),
						],
						SizedBox(
							width: listWidth,
							child: CommandListPanel(
								commands: listed,
								selectedId: current?.id,
								search: _search,
								onSearch: (_) => setState(() {}),
								onSelected: _select,
								onNew: _new,
							),
						),
						const SizedBox(width: AppMetrics.space12),
						Expanded(child: _detail(context, commands, current, saved)),
					],
				);
			}),
		);
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- UI-SECTIONS ---------- //
	// --------------------------------- //
	// --------------------------------- //

	Widget _detail(BuildContext context, List<SavedCommand> commands, SavedCommand? current, SavedCommand? saved)
	{
		final p = context.palette;
		final decoration = BoxDecoration(
			color: p.surface,
			borderRadius: const BorderRadius.horizontal(
				left: Radius.circular(AppMetrics.radiusInner),
				right: Radius.circular(AppMetrics.radiusOuter),
			),
		);

		if (current == null)
		{
			return Container(
				decoration: decoration,
				alignment: Alignment.center,
				child: Column(
					mainAxisSize: MainAxisSize.min,
					children: [
						Text('No saved commands yet', style: AppText.title.copyWith(color: p.text)),
						const SizedBox(height: AppMetrics.space12),
						AppButton(label: 'New command', kind: AppButtonKind.primary, onPressed: _new),
					],
				),
			);
		}

		return Container(
			decoration: decoration,
			clipBehavior: Clip.antiAlias,
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					Padding(
						padding: const EdgeInsets.fromLTRB(AppMetrics.space26, AppMetrics.space20, AppMetrics.space26, AppMetrics.space14),
						child: Row(
							children: [
								Expanded(
									child: Text(
										current.name.isEmpty ? 'Untitled' : current.name,
										maxLines: 2,
										overflow: TextOverflow.ellipsis,
										style: AppText.heading.copyWith(color: p.text),
									),
								),
								const SizedBox(width: AppMetrics.space16),
								SegmentedToggle<_Mode>(
									options: const [(_Mode.use, 'Use'), (_Mode.edit, 'Edit')],
									selected: _mode,
									disabled: _isNew ? const {_Mode.use: 'Save the command first'} : const {},
									onChanged: (m) => _setMode(m, saved),
								),
							],
						),
					),
					Expanded(
						child: _mode == _Mode.use
							? CommandRunner(key: ValueKey('run-${current.id}-${current.command.hashCode}'), command: current)
							: CommandEditor(
								key: ValueKey('edit-${current.id}'),
								draft: _draft ?? current,
								collections: CommandFilter.categories(commands),
								shells: ref.watch(shellsProvider),
								canSave: _isDirty(commands),
								onChanged: (d) => setState(() => _draft = d),
								onSave: _save,
								onDelete: _delete,
							),
					),
				],
			),
		);
	}
}
