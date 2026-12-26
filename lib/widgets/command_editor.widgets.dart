import 'package:flutter/material.dart';

import 'package:splitshell/models/command.models.dart';
import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/services/command_template.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/choice_field.widgets.dart';
import 'package:splitshell/widgets/controls.widgets.dart';

/// Vista "Edit" di un comando. Ogni modifica arriva a [onChanged] (bozza non salvata).
class CommandEditor extends StatefulWidget
{
	final SavedCommand draft;
	final List<String> collections;
	final List<ShellInfo> shells;
	final bool canSave;
	final ValueChanged<SavedCommand> onChanged;
	final VoidCallback onSave;
	final VoidCallback onDelete;

	const CommandEditor({
		super.key,
		required this.draft,
		required this.collections,
		required this.shells,
		required this.canSave,
		required this.onChanged,
		required this.onSave,
		required this.onDelete,
	});

	@override
	State<CommandEditor> createState() => _CommandEditorState();
}

class _CommandEditorState extends State<CommandEditor>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	late final _name = TextEditingController(text: widget.draft.name);
	late final _category = TextEditingController(text: widget.draft.category);
	late final _command = TextEditingController(text: widget.draft.command);

	/// Campi dei parametri per nome: restano anche se il segnaposto viene tolto e rimesso.
	final _labels = <String, TextEditingController>{};
	final _defaults = <String, TextEditingController>{};
	final _options = <String, TextEditingController>{};

	SavedCommand get _draft => widget.draft;

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void initState()
	{
		super.initState();
		for (final p in _draft.params) _ensureControllers(p);
	}

	@override
	void dispose()
	{
		_name.dispose();
		_category.dispose();
		_command.dispose();
		for (final c in [..._labels.values, ..._defaults.values, ..._options.values]) c.dispose();
		super.dispose();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	void _ensureControllers(CommandParam p)
	{
		_labels.putIfAbsent(p.name, () => TextEditingController(text: p.label));
		_defaults.putIfAbsent(p.name, () => TextEditingController(text: p.defaultValue));
		_options.putIfAbsent(p.name, () => TextEditingController(text: p.choices.join(', ')));
	}

	void _emit(SavedCommand next) => widget.onChanged(next);

	void _onCommandChanged(String text)
	{
		final params = CommandTemplate.syncParams(text, _draft.params);
		for (final p in params) _ensureControllers(p);
		_emit(_draft.copyWith(command: text, params: params));
	}

	void _updateParam(String name, CommandParam Function(CommandParam p) change)
	{
		_emit(_draft.copyWith(params: [for (final p in _draft.params) p.name == name ? change(p) : p]));
	}

	static List<String> _parseOptions(String text) => text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		final params = CommandTemplate.syncParams(_draft.command, _draft.params);

		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				Expanded(
					child: ListView(
						padding: const EdgeInsets.fromLTRB(AppMetrics.space26, AppMetrics.space6, AppMetrics.space26, AppMetrics.space20),
						children: [
							_identityRow(context),
							const SizedBox(height: AppMetrics.space18),
							const FieldLabel('Command'),
							const SizedBox(height: 7),
							TextField(
								controller: _command,
								minLines: 3,
								maxLines: 8,
								onChanged: _onCommandChanged,
								style: AppText.codeLarge.copyWith(color: p.text),
							),
							const SizedBox(height: 7),
							Text.rich(
								TextSpan(children: [
									const TextSpan(text: 'Keep the command on a single line (chain commands with '),
									TextSpan(text: ';', style: AppText.code.copyWith(color: p.accent)),
									const TextSpan(text: ' or '),
									TextSpan(text: '&&', style: AppText.code.copyWith(color: p.accent)),
									const TextSpan(text: '). Write a name between double braces to create a parameter, for example '),
									TextSpan(text: '{{port}}', style: AppText.code.copyWith(color: p.accent)),
								]),
								style: AppText.caption.copyWith(color: p.textSoft),
							),
							if (_draft.command.trim().contains('\n')) ...[
								const SizedBox(height: AppMetrics.space8),
								_multiLineWarning(context),
							],
							const SizedBox(height: AppMetrics.space18),
							_paramsSection(context, params),
						],
					),
				),
				Padding(
					padding: const EdgeInsets.fromLTRB(AppMetrics.space14, AppMetrics.space14, AppMetrics.space26, AppMetrics.space20),
					child: Row(
						children: [
							AppButton(label: 'Delete command', kind: AppButtonKind.danger, onPressed: widget.onDelete),
							const Spacer(),
							AppButton(label: 'Save', kind: AppButtonKind.primary, onPressed: widget.canSave ? widget.onSave : null),
						],
					),
				),
			],
		);
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- UI-SECTIONS ---------- //
	// --------------------------------- //
	// --------------------------------- //

	Widget _identityRow(BuildContext context)
	{
		final p = context.palette;
		return Row(
			crossAxisAlignment: CrossAxisAlignment.start,
			children: [
				Expanded(
					flex: 2,
					child: _labeled('Name', TextField(
						controller: _name,
						style: AppText.body.copyWith(color: p.text),
						onChanged: (v) => _emit(_draft.copyWith(name: v)),
					)),
				),
				const SizedBox(width: AppMetrics.space14),
				Expanded(
					flex: 2,
					child: _labeled('Collection', ChoiceField(
						controller: _category,
						choices: widget.collections,
						hint: SavedCommand.noCategory,
						onChanged: (v) => _emit(_draft.copyWith(category: v)),
					)),
				),
				const SizedBox(width: AppMetrics.space14),
				Expanded(
					flex: 2,
					child: _labeled('Shell', _shellDropdown(context)),
				),
			],
		);
	}

	Widget _shellDropdown(BuildContext context)
	{
		final p = context.palette;
		final known = widget.shells.any((s) => s.id == _draft.shellId);
		return DropdownButtonFormField<String>(
			initialValue: _draft.shellId,
			isExpanded: true,
			dropdownColor: p.surfaceRaised,
			borderRadius: AppMetrics.borderRadiusGroup,
			style: AppText.body.copyWith(color: p.text),
			icon: Icon(Icons.arrow_drop_down, color: p.icon),
			items: [
				const DropdownMenuItem(value: '', child: Text('Default')),
				for (final shell in widget.shells) DropdownMenuItem(value: shell.id, child: Text(shell.name, overflow: TextOverflow.ellipsis)),
				// Shell salvata ma non più disponibile: la mostro per non perderla.
				if (_draft.shellId.isNotEmpty && !known) DropdownMenuItem(value: _draft.shellId, child: Text('${_draft.shellId} (not found)')),
			],
			onChanged: (v) => _emit(_draft.copyWith(shellId: v ?? '')),
		);
	}

	/// Avviso per i comandi su più righe: con Ctrl+K vengono spezzati in alcune shell.
	Widget _multiLineWarning(BuildContext context)
	{
		final p = context.palette;
		return Container(
			padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space12, vertical: AppMetrics.space10),
			decoration: BoxDecoration(
				color: p.warning.withValues(alpha: 0.12),
				borderRadius: AppMetrics.borderRadiusControl,
				border: Border.all(color: p.warning.withValues(alpha: 0.5)),
			),
			child: Row(
				crossAxisAlignment: CrossAxisAlignment.start,
				children: [
					Icon(Icons.warning_amber_rounded, size: AppMetrics.iconSize + 2, color: p.warning),
					const SizedBox(width: AppMetrics.space10),
					Expanded(
						child: Text(
							'This command has more than one line. It still works with Run, but Ctrl+K '
							'(and the last-command suggestion) will split it in Windows PowerShell 5.1 and cmd. '
							'Put it on a single line to avoid that.',
							style: AppText.caption.copyWith(color: p.text),
						),
					),
				],
			),
		);
	}

	Widget _paramsSection(BuildContext context, List<CommandParam> params)
	{
		final p = context.palette;
		final header = AppText.small.copyWith(color: p.textMuted);

		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				Text('Parameters', style: AppText.body.copyWith(color: p.text, fontWeight: FontWeight.w700)),
				const SizedBox(height: AppMetrics.space8),
				if (params.isEmpty)
					Text('No parameters yet.', style: AppText.body.copyWith(color: p.textSoft))
				else ...[
					_gridRow([
						Text('Name', style: header),
						Text('Label', style: header),
						Text('Type', style: header),
						Text('Default value', style: header),
					]),
					for (final param in params) ...[
						const SizedBox(height: AppMetrics.space8),
						_paramRow(context, param),
						if (param.type == ParamType.choice) ...[
							const SizedBox(height: AppMetrics.space6),
							_optionsRow(context, param),
						],
					],
				],
			],
		);
	}

	Widget _paramRow(BuildContext context, CommandParam param)
	{
		final p = context.palette;
		_ensureControllers(param);

		return _gridRow([
			Text(param.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.codeStrong.copyWith(color: p.accent)),
			_smallField(
				TextField(
					controller: _labels[param.name],
					style: AppText.body.copyWith(color: p.text),
					decoration: InputDecoration(hintText: param.name),
					onChanged: (v) => _updateParam(param.name, (x) => x.copyWith(label: v)),
				),
			),
			_smallField(
				DropdownButtonFormField<ParamType>(
					initialValue: param.type,
					isExpanded: true,
					dropdownColor: p.surfaceRaised,
					borderRadius: AppMetrics.borderRadiusGroup,
					style: AppText.body.copyWith(color: p.text),
					icon: Icon(Icons.arrow_drop_down, color: p.icon),
					items: [for (final t in ParamType.values) DropdownMenuItem(value: t, child: Text(t.label))],
					onChanged: (t) => _updateParam(param.name, (x) => x.copyWith(type: t)),
				),
			),
			_smallField(
				TextField(
					controller: _defaults[param.name],
					style: AppText.code.copyWith(color: p.text),
					onChanged: (v) => _updateParam(param.name, (x) => x.copyWith(defaultValue: v)),
				),
			),
		]);
	}

	Widget _optionsRow(BuildContext context, CommandParam param)
	{
		final p = context.palette;
		return Row(
			children: [
				const Spacer(),
				Expanded(
					flex: 36,
					child: _smallField(
						TextField(
							controller: _options[param.name],
							style: AppText.code.copyWith(color: p.text),
							decoration: const InputDecoration(hintText: 'Options, separated by commas'),
							onChanged: (v) => _updateParam(param.name, (x) => x.copyWith(choices: _parseOptions(v))),
						),
					),
				),
			],
		);
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	Widget _labeled(String label, Widget field)
	{
		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [FieldLabel(label), const SizedBox(height: 7), field],
		);
	}

	/// Colonne della tabella parametri: 1 / 1.3 / 1 / 1.3 (come nel mockup).
	Widget _gridRow(List<Widget> cells)
	{
		const flex = [10, 13, 10, 13];
		return Row(
			children: [
				for (final (i, cell) in cells.indexed) ...[
					if (i > 0) const SizedBox(width: AppMetrics.space8),
					Expanded(flex: flex[i], child: Align(alignment: Alignment.centerLeft, child: cell)),
				],
			],
		);
	}

	Widget _smallField(Widget child)
	{
		return Theme(
			data: Theme.of(context).copyWith(
				inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
					contentPadding: const EdgeInsets.symmetric(horizontal: AppMetrics.space10, vertical: AppMetrics.space10),
				),
			),
			child: child,
		);
	}
}
