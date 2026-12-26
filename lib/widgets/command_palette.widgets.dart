import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/commands.controllers.dart';
import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/models/command.models.dart';
import 'package:splitshell/services/command_filter.services.dart';
import 'package:splitshell/services/command_template.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';

/// Palette "Insert command": cerca un comando salvato e lo scrive nel pannello attivo
/// (con i valori predefiniti), senza eseguirlo.
class CommandPalette extends ConsumerStatefulWidget
{
	const CommandPalette({super.key});

	@override
	ConsumerState<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends ConsumerState<CommandPalette>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	static const _maxItems = 8;

	final _search = TextEditingController();
	final _focus = FocusNode();
	int _selected = 0;

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void initState()
	{
		super.initState();
		// Il terminale tiene il focus: va preso esplicitamente, altrimenti i tasti vanno alla shell.
		WidgetsBinding.instance.addPostFrameCallback((_)
		{
			if (mounted) _focus.requestFocus();
		});
	}

	@override
	void dispose()
	{
		_search.dispose();
		_focus.dispose();
		super.dispose();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	List<SavedCommand> _results()
	{
		final commands = ref.watch(commandsProvider).value ?? const <SavedCommand>[];
		final found = CommandFilter.search(commands, _search.text);
		return found.take(_maxItems).toList();
	}

	void _close() => ref.read(commandPaletteProvider.notifier).close();

	void _insert(SavedCommand command)
	{
		final values = {for (final p in CommandTemplate.syncParams(command.command, command.params)) p.name: p.defaultValue};
		final text = CommandTemplate.render(command.command, values);
		_close();
		// Più righe: vengono incollate così come sono.
		ref.read(sessionsProvider.notifier).insertInActivePane(CommandTemplate.lines(text).join('\n'));
	}

	KeyEventResult _onKey(FocusNode node, KeyEvent event, List<SavedCommand> results)
	{
		if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
		final key = event.logicalKey;
		if (key == LogicalKeyboardKey.escape)
		{
			_close();
			return KeyEventResult.handled;
		}
		if (key == LogicalKeyboardKey.arrowDown && results.isNotEmpty)
		{
			setState(() => _selected = (_selected + 1) % results.length);
			return KeyEventResult.handled;
		}
		if (key == LogicalKeyboardKey.arrowUp && results.isNotEmpty)
		{
			setState(() => _selected = (_selected - 1 + results.length) % results.length);
			return KeyEventResult.handled;
		}
		if ((key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) && results.isNotEmpty)
		{
			_insert(results[_selected.clamp(0, results.length - 1)]);
			return KeyEventResult.handled;
		}
		return KeyEventResult.ignored;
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
		final results = _results();

		return Focus(
			onKeyEvent: (node, event) => _onKey(node, event, results),
			child: Container(
				width: AppMetrics.paletteWidth,
				padding: const EdgeInsets.all(AppMetrics.space8),
				decoration: BoxDecoration(
					color: p.surfaceRaised,
					borderRadius: const BorderRadius.only(
						topLeft: Radius.circular(AppMetrics.radiusPopover),
						topRight: Radius.circular(AppMetrics.radiusTiny - 1),
						bottomLeft: Radius.circular(AppMetrics.radiusPopover),
						bottomRight: Radius.circular(AppMetrics.radiusPopover),
					),
					boxShadow: [BoxShadow(color: p.shadow, blurRadius: 50, offset: const Offset(0, 18))],
				),
				child: Column(
					mainAxisSize: MainAxisSize.min,
					crossAxisAlignment: CrossAxisAlignment.stretch,
					children: [
						Padding(
							padding: const EdgeInsets.fromLTRB(AppMetrics.space10, AppMetrics.space6, AppMetrics.space10, AppMetrics.space8),
							child: Text('Goes to the active pane, with default values', style: AppText.small.copyWith(color: p.textSoft)),
						),
						TextField(
							controller: _search,
							focusNode: _focus,
							autofocus: true,
							onChanged: (_) => setState(() => _selected = 0),
							style: AppText.body.copyWith(color: p.text),
							decoration: InputDecoration(
								hintText: 'Search saved commands',
								fillColor: p.background,
								enabledBorder: const OutlineInputBorder(borderRadius: AppMetrics.borderRadiusControl, borderSide: BorderSide.none),
							),
						),
						const SizedBox(height: AppMetrics.space6),
						if (results.isEmpty)
							Padding(
								padding: const EdgeInsets.all(AppMetrics.space12),
								child: Text('No saved commands found.', style: AppText.body.copyWith(color: p.textSoft)),
							),
						for (final (i, command) in results.indexed)
							Padding(
								padding: const EdgeInsets.only(top: AppMetrics.space2),
								child: _item(context, command, i == _selected),
							),
						TextButton(
							onPressed: ()
							{
								_close();
								ref.read(sectionProvider.notifier).go(AppSection.commands);
							},
							style: TextButton.styleFrom(
								alignment: Alignment.centerLeft,
								foregroundColor: p.accent,
								padding: const EdgeInsets.all(AppMetrics.space12),
								textStyle: AppText.body,
							),
							child: const Text('All saved commands'),
						),
					],
				),
			),
		);
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- UI-SECTIONS ---------- //
	// --------------------------------- //
	// --------------------------------- //

	Widget _item(BuildContext context, SavedCommand command, bool selected)
	{
		final p = context.palette;
		return Material(
			color: selected ? p.surfaceHigh : p.surface,
			borderRadius: AppMetrics.borderRadiusControl,
			clipBehavior: Clip.antiAlias,
			child: InkWell(
				onTap: () => _insert(command),
				child: Padding(
					padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space12, vertical: AppMetrics.space10),
					child: Column(
						crossAxisAlignment: CrossAxisAlignment.start,
						children: [
							Text(command.name, style: AppText.body.copyWith(color: p.text)),
							const SizedBox(height: 3),
							Text(
								command.command.split('\n').first,
								maxLines: 1,
								overflow: TextOverflow.ellipsis,
								style: AppText.mono(AppTextSize.tiny).copyWith(color: p.textSoft),
							),
						],
					),
				),
			),
		);
	}
}
