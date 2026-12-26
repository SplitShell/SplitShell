import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/controllers/shells.controllers.dart';
import 'package:splitshell/models/command.models.dart';
import 'package:splitshell/models/settings.models.dart';
import 'package:splitshell/services/command_template.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/command_list.widgets.dart';
import 'package:splitshell/widgets/controls.widgets.dart';

/// Vista "Use" di un comando: valori dei parametri, dove eseguirlo, anteprima e Run.
class CommandRunner extends ConsumerStatefulWidget
{
	final SavedCommand command;

	const CommandRunner({super.key, required this.command});

	@override
	ConsumerState<CommandRunner> createState() => _CommandRunnerState();
}

class _CommandRunnerState extends ConsumerState<CommandRunner>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	late final List<CommandParam> _params = CommandTemplate.syncParams(widget.command.command, widget.command.params);
	late final Map<String, TextEditingController> _values = {
		for (final p in _params) p.name: TextEditingController(text: p.defaultValue),
	};

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void dispose()
	{
		for (final c in _values.values) c.dispose();
		super.dispose();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	Map<String, String> _currentValues() => {for (final e in _values.entries) e.key: e.value.text};

	Future<void> _browse(String name) async
	{
		final current = _values[name]!.text;
		final folder = await getDirectoryPath(initialDirectory: current.isEmpty ? null : current, confirmButtonText: 'Select');
		if (folder != null) setState(() => _values[name]!.text = folder);
	}

	void _run()
	{
		final text = CommandTemplate.render(widget.command.command, _currentValues());
		final lines = CommandTemplate.lines(text);
		if (lines.isEmpty) return;

		final shell = findShell(ref.read(shellsProvider), widget.command.shellId);
		ref.read(sessionsProvider.notifier).runCommand(
			lines,
			target: ref.read(settingsProvider).runTarget,
			shell: shell,
			name: widget.command.name,
		);
		ref.read(sectionProvider.notifier).go(AppSection.sessions);
	}

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				Expanded(
					child: ListView(
						padding: const EdgeInsets.fromLTRB(AppMetrics.space26, AppMetrics.space6, AppMetrics.space26, AppMetrics.space20),
						children: [
							for (final param in _params) ...[
								_paramField(context, param),
								const SizedBox(height: AppMetrics.space18),
							],
							if (_params.isEmpty) ...[
								Text('This command has no parameters: it is ready to run.', style: AppText.body.copyWith(color: context.palette.textSoft)),
								const SizedBox(height: AppMetrics.space18),
							],
							_targetField(context),
						],
					),
				),
				_runBar(context),
			],
		);
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- UI-SECTIONS ---------- //
	// --------------------------------- //
	// --------------------------------- //

	Widget _paramField(BuildContext context, CommandParam param)
	{
		final p = context.palette;
		final controller = _values[param.name]!;
		final textField = TextField(
			controller: controller,
			onChanged: (_) => setState(() {}),
			style: AppText.code.copyWith(color: p.text, fontSize: 14),
			keyboardType: param.type == ParamType.number ? TextInputType.number : TextInputType.text,
			inputFormatters: param.type == ParamType.number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))] : null,
		);

		final Widget input = switch (param.type)
		{
			ParamType.choice when param.choices.isNotEmpty => ChoiceChips<String>(
				options: [for (final c in param.choices) (c, c)],
				selected: controller.text,
				onChanged: (v) => setState(() => controller.text = v),
			),
			ParamType.folder => Row(
				children: [
					Expanded(child: textField),
					const SizedBox(width: AppMetrics.space8),
					AppButton(label: 'Browse', onPressed: () => _browse(param.name), height: AppMetrics.fieldHeight),
				],
			),
			_ => textField,
		};

		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				FieldLabel(param.displayLabel),
				const SizedBox(height: 7),
				input,
			],
		);
	}

	Widget _targetField(BuildContext context)
	{
		final target = ref.watch(settingsProvider.select((s) => s.runTarget));
		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				const FieldLabel('Run in'),
				const SizedBox(height: 7),
				ChoiceChips<RunTarget>(
					options: [for (final t in RunTarget.values) (t, t.label)],
					selected: target,
					onChanged: (t) => ref.read(settingsProvider.notifier).update((s) => s.copyWith(runTarget: t)),
				),
			],
		);
	}

	Widget _runBar(BuildContext context)
	{
		final p = context.palette;
		final shell = findShell(ref.watch(shellsProvider), widget.command.shellId) ?? ref.watch(defaultShellProvider);
		final session = ref.watch(sessionsProvider.select((s) => s.current?.name));

		return Container(
			margin: const EdgeInsets.fromLTRB(AppMetrics.space14, 0, AppMetrics.space14, AppMetrics.space14),
			padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space18, vertical: AppMetrics.space16),
			decoration: BoxDecoration(
				color: p.background,
				borderRadius: const BorderRadius.only(
					topLeft: Radius.circular(AppMetrics.radiusControl),
					topRight: Radius.circular(AppMetrics.radiusControl),
					bottomLeft: Radius.circular(AppMetrics.radiusControl),
					bottomRight: Radius.circular(AppMetrics.radiusPopover),
				),
			),
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					CommandText(command: widget.command.command, values: _currentValues(), style: AppText.codeLarge, prefix: '> '),
					const SizedBox(height: AppMetrics.space14),
					Row(
						children: [
							Expanded(
								child: Text(
									'In ${shell?.name ?? 'the default shell'}${session == null ? '' : ', session $session'}',
									style: AppText.caption.copyWith(color: p.textMuted),
								),
							),
							AppButton(label: 'Run', kind: AppButtonKind.primary, onPressed: widget.command.command.trim().isEmpty ? null : _run),
						],
					),
				],
			),
		);
	}
}
