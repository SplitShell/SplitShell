import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/models/session.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/controls.widgets.dart';
import 'package:splitshell/widgets/dialogs.widgets.dart';

/// Colonna delle sessioni: ogni sessione si apre mostrando le sue finestre.
class SessionsSidebar extends ConsumerWidget
{
	const SessionsSidebar({super.key});

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	static Future<void> renameSession(BuildContext context, WidgetRef ref, TermSession session) async
	{
		final name = await showTextInputDialog(context, title: 'Rename session', label: 'Name', initial: session.name, confirmLabel: 'Rename');
		if (name != null) ref.read(sessionsProvider.notifier).renameSession(session.id, name);
	}

	static Future<void> deleteSession(BuildContext context, WidgetRef ref, TermSession session) async
	{
		final confirmed = await showConfirmDialog(
			context,
			title: 'Delete session?',
			message: '"${session.name}" and its ${session.windows.length} window(s) will be closed.',
			confirmLabel: 'Delete',
			danger: true,
		);
		if (confirmed) ref.read(sessionsProvider.notifier).deleteSession(session.id);
	}

	static Future<void> renameWindow(BuildContext context, WidgetRef ref, TermSession session, TermWindow window) async
	{
		final name = await showTextInputDialog(context, title: 'Rename window', label: 'Name', initial: window.name, confirmLabel: 'Rename');
		if (name != null) ref.read(sessionsProvider.notifier).renameWindow(session.id, window.id, name);
	}

	void _sessionMenu(BuildContext context, WidgetRef ref, TermSession session, Offset position)
	{
		final controller = ref.read(sessionsProvider.notifier);
		final running = controller.isRunning(session.id);
		showContextActions(context, position, [
			MenuAction('Rename', () => renameSession(context, ref, session)),
			if (running) MenuAction('Stop', () => controller.stopSession(session.id)),
			if (!running) MenuAction('Start', () => controller.startSession(session.id)),
			MenuAction('Delete', () => deleteSession(context, ref, session), danger: true),
		]);
	}

	void _windowMenu(BuildContext context, WidgetRef ref, TermSession session, TermWindow window, Offset position)
	{
		showContextActions(context, position, [
			MenuAction('Rename', () => renameWindow(context, ref, session, window)),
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
		final state = ref.watch(sessionsProvider);
		final p = context.palette;

		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				ColumnTitle(
					'Sessions',
					trailing: AppIconButton(
						icon: Icons.add,
						tooltip: 'New session',
						color: p.accent,
						background: p.surfaceRaised,
						onPressed: () => ref.read(sessionsProvider.notifier).newSession(),
					),
				),
				const SizedBox(height: AppMetrics.space6),
				// Le sessioni si riordinano trascinandole (dall'intestazione).
				Expanded(
					child: ReorderableListView.builder(
						buildDefaultDragHandles: false,
						itemCount: state.sessions.length,
						onReorderItem: ref.read(sessionsProvider.notifier).moveSession,
						proxyDecorator: (child, index, animation) => DragProxy(animation: animation, child: child),
						itemBuilder: (context, i) => Padding(
							key: ValueKey(state.sessions[i].id),
							padding: const EdgeInsets.only(bottom: AppMetrics.space6),
							child: _session(context, ref, state, state.sessions[i], i),
						),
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

	Widget _session(BuildContext context, WidgetRef ref, SessionsState state, TermSession session, int index)
	{
		final p = context.palette;
		final open = session.id == state.currentId;
		final running = state.running.contains(session.id);
		final count = '${session.windows.length} win.';

		return Container(
			decoration: BoxDecoration(color: open ? p.surface : Colors.transparent, borderRadius: AppMetrics.borderRadiusCard),
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					// Solo l'intestazione trascina la sessione: le finestre sotto hanno il loro riordino.
					ReorderableDragStartListener(
						index: index,
						child: NavItem(
							label: session.name,
							selected: false,
							trailing: running ? count : 'stopped',
							leading: _statusDot(context, running),
							onTap: () => ref.read(sessionsProvider.notifier).selectSession(session.id),
							onSecondaryTap: (pos) => _sessionMenu(context, ref, session, pos),
							style: AppText.body.copyWith(color: p.text),
						),
					),
					if (open)
						Padding(
							padding: const EdgeInsets.fromLTRB(AppMetrics.space6, 0, AppMetrics.space6, AppMetrics.space8),
							child: ReorderableListView.builder(
								shrinkWrap: true,
								physics: const NeverScrollableScrollPhysics(),
								buildDefaultDragHandles: false,
								itemCount: session.windows.length,
								onReorderItem: (from, to) => ref.read(sessionsProvider.notifier).moveWindow(session.id, from, to),
								proxyDecorator: (child, i, animation) => DragProxy(animation: animation, child: child),
								itemBuilder: (context, i) => _window(context, ref, session, session.windows[i], i),
							),
						),
				],
			),
		);
	}

	/// Una finestra della sessione aperta; si trascina per riordinarla.
	Widget _window(BuildContext context, WidgetRef ref, TermSession session, TermWindow window, int index)
	{
		final p = context.palette;
		final active = window.id == session.activeWindowId;

		return ReorderableDragStartListener(
			key: ValueKey(window.id),
			index: index,
			child: Padding(
				padding: const EdgeInsets.only(top: AppMetrics.space2),
				child: NavItem(
					label: window.name,
					selected: active,
					selectedColor: p.surfaceHigh,
					style: AppText.ui(14),
					padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space10, vertical: AppMetrics.space8),
					leading: MiniLayout(window: window, highlight: active),
					onTap: () => ref.read(sessionsProvider.notifier).selectWindow(session.id, window.id),
					onSecondaryTap: (pos) => _windowMenu(context, ref, session, window, pos),
				),
			),
		);
	}

	Widget _statusDot(BuildContext context, bool running)
	{
		final p = context.palette;
		return Container(
			width: 9,
			height: 9,
			decoration: BoxDecoration(
				color: running ? p.accent : Colors.transparent,
				border: running ? null : Border.all(color: p.idle, width: 2),
				borderRadius: BorderRadius.circular(3),
			),
		);
	}
}

/// Anteprima in miniatura della disposizione dei pannelli di una finestra.
class MiniLayout extends StatelessWidget
{
	final TermWindow window;
	final bool highlight;

	const MiniLayout({super.key, required this.window, required this.highlight});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return CustomPaint(
			size: const Size(26, 18),
			painter: _MiniLayoutPainter(
				rects: PaneTree.layout(window.root),
				activeId: window.activePaneId,
				color: p.idle,
				activeColor: highlight ? p.accent : p.idle,
			),
		);
	}
}

class _MiniLayoutPainter extends CustomPainter
{
	final Map<String, Rect> rects;
	final String activeId;
	final Color color;
	final Color activeColor;

	const _MiniLayoutPainter({required this.rects, required this.activeId, required this.color, required this.activeColor});

	@override
	void paint(Canvas canvas, Size size)
	{
		for (final entry in rects.entries)
		{
			final r = entry.value;
			final rect = Rect.fromLTWH(r.left * size.width, r.top * size.height, r.width * size.width - 2, r.height * size.height - 2);
			canvas.drawRRect(
				RRect.fromRectAndRadius(rect, const Radius.circular(AppMetrics.radiusMini)),
				Paint()..color = entry.key == activeId ? activeColor : color,
			);
		}
	}

	@override
	bool shouldRepaint(covariant _MiniLayoutPainter old) => old.rects != rects || old.activeId != activeId || old.activeColor != activeColor;
}
