import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/models/session.models.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/palette.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/controls.widgets.dart';
import 'package:splitshell/widgets/sessions_sidebar.widgets.dart';

/// Barra in basso, in stile tmux: sessione corrente, finestre (cliccabili),
/// promemoria delle scorciatoie e "Insert command".
/// [floating] = versione sovrapposta ai terminali (modalità Focus).
class StatusBar extends ConsumerWidget
{
	final bool floating;

	const StatusBar({super.key, this.floating = false});

	static const _hints = [('%', 'split right'), ('"', 'split down'), ('c', 'new window'), ('f', 'focus')];

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	void _windowMenu(BuildContext context, WidgetRef ref, TermSession session, TermWindow window, Offset position)
	{
		showContextActions(context, position, [
			MenuAction('Rename', () => SessionsSidebar.renameWindow(context, ref, session, window)),
			MenuAction('Close', () => ref.read(sessionsProvider.notifier).closeWindow(session.id, window.id), danger: true),
		]);
	}

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context, WidgetRef ref)
	{
		final p = context.palette;
		final session = ref.watch(sessionsProvider.select((s) => s.current));

		final content = SizedBox(
			height: AppMetrics.footerHeight,
			child: Padding(
				padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space12),
				child: LayoutBuilder(builder: (context, constraints)
				{
					final showHints = constraints.maxWidth >= AppMetrics.statusHintsMinWidth;
					return Row(
						children: [
							if (session != null) ...[
								Text(session.name, style: AppText.small.copyWith(color: p.accent, fontWeight: FontWeight.w700)),
								const SizedBox(width: AppMetrics.space14),
								Expanded(child: _windows(context, ref, session)),
							]
							else
								const Spacer(),
							if (showHints) ...[
								const SizedBox(width: AppMetrics.space16),
								_hintsText(p),
							],
							const SizedBox(width: AppMetrics.space12),
							AppButton(
								label: 'Insert',
								kind: AppButtonKind.primary,
								height: AppMetrics.statusChipHeight,
								onPressed: () => ref.read(commandPaletteProvider.notifier).toggle(),
								trailing: Text('Ctrl+K', style: AppText.small.copyWith(color: p.onAccent)),
							),
						],
					);
				}),
			),
		);

		return floating ? FloatingCard(child: content) : content;
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- UI-SECTIONS ---------- //
	// --------------------------------- //
	// --------------------------------- //

	/// Finestre della sessione, scorrevoli in orizzontale se sono tante.
	/// Si riordinano trascinandole: cambia anche il numero (Ctrl+B 1…9).
	Widget _windows(BuildContext context, WidgetRef ref, TermSession session)
	{
		final p = context.palette;
		final controller = ref.read(sessionsProvider.notifier);

		return ReorderableListView.builder(
			scrollDirection: Axis.horizontal,
			buildDefaultDragHandles: false,
			itemCount: session.windows.length,
			onReorderItem: (from, to) => controller.moveWindow(session.id, from, to),
			proxyDecorator: (child, i, animation) => DragProxy(animation: animation, child: child),
			itemBuilder: (context, i) => _windowChip(context, ref, session, session.windows[i], i),
			footer: Center(
				child: AppIconButton(
					icon: Icons.add,
					tooltip: 'New window (Prefix c)',
					size: AppMetrics.statusChipHeight,
					color: p.textMuted,
					onPressed: () => controller.newWindow(),
				),
			),
		);
	}

	Widget _windowChip(BuildContext context, WidgetRef ref, TermSession session, TermWindow window, int index)
	{
		final p = context.palette;
		final selected = window.id == session.activeWindowId;

		return ReorderableDragStartListener(
			key: ValueKey(window.id),
			index: index,
			child: Padding(
				padding: const EdgeInsets.only(right: AppMetrics.space4),
				child: Center(child: _windowButton(context, ref, session, window, index, selected, p)),
			),
		);
	}

	Widget _windowButton(BuildContext context, WidgetRef ref, TermSession session, TermWindow window, int index, bool selected, AppPalette p)
	{
		return GestureDetector(
			onSecondaryTapUp: (d) => _windowMenu(context, ref, session, window, d.globalPosition),
			child: TextButton(
				onPressed: () => ref.read(sessionsProvider.notifier).selectWindow(session.id, window.id),
				style: TextButton.styleFrom(
					backgroundColor: selected ? p.surfaceHigh : Colors.transparent,
					foregroundColor: selected ? p.textStrong : p.icon,
					minimumSize: const Size(0, AppMetrics.statusChipHeight),
					fixedSize: const Size.fromHeight(AppMetrics.statusChipHeight),
					padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space10),
					shape: const RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusSmall),
					textStyle: AppText.small,
				),
				child: Text.rich(
					TextSpan(children: [
						TextSpan(text: '${index + 1}:', style: TextStyle(color: selected ? p.accent : p.textMuted)),
						TextSpan(text: window.name),
					]),
				),
			),
		);
	}

	Widget _hintsText(AppPalette p)
	{
		final muted = AppText.small.copyWith(color: p.textMuted);
		return Text.rich(
			TextSpan(children: [
				const TextSpan(text: 'Ctrl+B, then '),
				for (final (i, (key, label)) in _hints.indexed) ...[
					if (i > 0) const TextSpan(text: '  ·  '),
					TextSpan(text: key, style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
					TextSpan(text: ' $label'),
				],
			]),
			style: muted,
			maxLines: 1,
		);
	}
}
