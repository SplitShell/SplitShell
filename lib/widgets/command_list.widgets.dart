import 'package:flutter/material.dart';

import 'package:splitshell/models/command.models.dart';
import 'package:splitshell/services/command_template.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/controls.widgets.dart';

/// Colonna "Collections": All + una voce per categoria, con il conteggio.
class CollectionsColumn extends StatelessWidget
{
	static const all = 'All';

	final List<SavedCommand> commands;
	final String selected;
	final ValueChanged<String> onSelected;

	const CollectionsColumn({super.key, required this.commands, required this.selected, required this.onSelected});

	@override
	Widget build(BuildContext context)
	{
		final counts = <String, int>{};
		for (final c in commands) counts[c.categoryLabel] = (counts[c.categoryLabel] ?? 0) + 1;
		final names = counts.keys.toList()..sort((a, b)
		{
			if (a == SavedCommand.noCategory) return 1;
			if (b == SavedCommand.noCategory) return -1;
			return a.toLowerCase().compareTo(b.toLowerCase());
		});

		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				const ColumnTitle('Collections'),
				Expanded(
					child: ListView(
						children: [
							for (final name in [all, ...names])
								Padding(
									padding: const EdgeInsets.only(bottom: AppMetrics.space2),
									child: NavItem(
										label: name,
										selected: name == selected,
										trailing: '${name == all ? commands.length : counts[name]}',
										onTap: () => onSelected(name),
									),
								),
						],
					),
				),
			],
		);
	}
}

/// Elenco dei comandi con ricerca e pulsante "New".
class CommandListPanel extends StatelessWidget
{
	final List<SavedCommand> commands;
	final String? selectedId;
	final TextEditingController search;
	final ValueChanged<String> onSearch;
	final ValueChanged<SavedCommand> onSelected;
	final VoidCallback onNew;

	const CommandListPanel({
		super.key,
		required this.commands,
		required this.selectedId,
		required this.search,
		required this.onSearch,
		required this.onSelected,
		required this.onNew,
	});

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Container(
			decoration: BoxDecoration(
				color: p.surface,
				borderRadius: const BorderRadius.horizontal(
					left: Radius.circular(AppMetrics.radiusOuter),
					right: Radius.circular(AppMetrics.radiusInner),
				),
			),
			clipBehavior: Clip.antiAlias,
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					Padding(
						padding: const EdgeInsets.all(AppMetrics.space14),
						child: Row(
							children: [
								Expanded(
									child: SizedBox(
										height: AppMetrics.fieldHeightSmall,
										child: TextField(
											controller: search,
											onChanged: onSearch,
											style: AppText.body.copyWith(color: p.text),
											decoration: InputDecoration(
												hintText: 'Search by name or text',
												fillColor: p.background,
												contentPadding: const EdgeInsets.symmetric(horizontal: AppMetrics.space14, vertical: AppMetrics.space10),
												enabledBorder: const OutlineInputBorder(borderRadius: AppMetrics.borderRadiusControl, borderSide: BorderSide.none),
											),
										),
									),
								),
								const SizedBox(width: AppMetrics.space8),
								AppButton(label: 'New', onPressed: onNew, height: AppMetrics.fieldHeightSmall),
							],
						),
					),
					Expanded(
						child: commands.isEmpty
							? Padding(
								padding: const EdgeInsets.all(AppMetrics.space20),
								child: Text('No commands found. Change the search or create a new one.', style: AppText.body.copyWith(color: p.textSoft)),
							)
							: ListView.separated(
								padding: const EdgeInsets.fromLTRB(AppMetrics.space8, 0, AppMetrics.space8, AppMetrics.space10),
								itemCount: commands.length,
								separatorBuilder: (_, _) => const SizedBox(height: AppMetrics.space2),
								itemBuilder: (context, i) => _item(context, commands[i]),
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

	Widget _item(BuildContext context, SavedCommand command)
	{
		final p = context.palette;
		final selected = command.id == selectedId;

		return Material(
			color: selected ? p.surfaceHigh : Colors.transparent,
			borderRadius: BorderRadius.circular(AppMetrics.radiusGroup),
			clipBehavior: Clip.antiAlias,
			child: InkWell(
				onTap: () => onSelected(command),
				child: Padding(
					padding: const EdgeInsets.all(AppMetrics.space12),
					child: Column(
						crossAxisAlignment: CrossAxisAlignment.stretch,
						children: [
							Row(
								children: [
									Expanded(child: Text(command.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(color: p.text))),
									const SizedBox(width: AppMetrics.space8),
									Text(command.categoryLabel, style: AppText.small.copyWith(color: p.textMuted)),
								],
							),
							const SizedBox(height: 5),
							CommandText(command: command.command.split('\n').first, style: AppText.codeSmall, maxLines: 1),
						],
					),
				),
			),
		);
	}
}

/// Testo di un comando con i parametri evidenziati.
/// Con [values] i parametri mostrano il valore scelto.
class CommandText extends StatelessWidget
{
	final String command;
	final Map<String, String> values;
	final TextStyle style;
	final int? maxLines;
	final String prefix;

	const CommandText({super.key, required this.command, required this.style, this.values = const {}, this.maxLines, this.prefix = ''});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Text.rich(
			TextSpan(children: [
				if (prefix.isNotEmpty) TextSpan(text: prefix, style: TextStyle(color: p.accent)),
				for (final (text, param) in CommandTemplate.segments(command, values))
					TextSpan(text: text, style: TextStyle(color: param == null ? (values.isEmpty ? p.textSoft : p.text) : p.accent)),
			]),
			style: style,
			maxLines: maxLines,
			overflow: maxLines == null ? null : TextOverflow.ellipsis,
		);
	}
}
