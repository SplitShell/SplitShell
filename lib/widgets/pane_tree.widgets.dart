import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/controllers/shells.controllers.dart';
import 'package:splitshell/models/pane.models.dart';
import 'package:splitshell/models/session.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/controls.widgets.dart';
import 'package:splitshell/widgets/terminal.widgets.dart';

/// Area dei pannelli di una finestra.
class PaneArea extends StatelessWidget
{
	final TermWindow window;

	const PaneArea({super.key, required this.window});

	@override
	Widget build(BuildContext context)
	{
		final rects = PaneTree.layout(window.root);
		return PaneTreeView(node: window.root, rects: rects);
	}
}

/// Disegna l'albero dei pannelli in modo ricorsivo.
/// [rects] = posizione di ogni pannello nell'area (0..1), serve per gli angoli.
class PaneTreeView extends StatelessWidget
{
	final PaneNode node;
	final Map<String, Rect> rects;

	const PaneTreeView({super.key, required this.node, required this.rects});

	@override
	Widget build(BuildContext context)
	{
		return switch (node)
		{
			PaneLeaf(:final id) => PaneView(key: ValueKey(id), id: id, rect: rects[id] ?? Rect.zero),
			PaneSplit split => SplitView(key: ValueKey(split.id), split: split, rects: rects),
		};
	}
}

/// Due pannelli affiancati (o sovrapposti). Lo spazio tra i due si trascina.
class SplitView extends ConsumerWidget
{
	final PaneSplit split;
	final Map<String, Rect> rects;

	const SplitView({super.key, required this.split, required this.rects});

	@override
	Widget build(BuildContext context, WidgetRef ref)
	{
		final horizontal = split.axis == Axis.horizontal;

		return LayoutBuilder(builder: (context, constraints)
		{
			final total = horizontal ? constraints.maxWidth : constraints.maxHeight;
			final available = (total - AppMetrics.paneGap).clamp(1.0, double.infinity);
			final firstSize = available * split.ratio;

			void onDrag(double delta) => ref.read(sessionsProvider.notifier).setRatio(split.id, (firstSize + delta) / available);

			return Flex(
				direction: split.axis,
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					SizedBox(
						width: horizontal ? firstSize : null,
						height: horizontal ? null : firstSize,
						child: PaneTreeView(node: split.first, rects: rects),
					),
					_GapHandle(axis: split.axis, onDrag: onDrag),
					Expanded(child: PaneTreeView(node: split.second, rects: rects)),
				],
			);
		});
	}
}

/// Spazio tra due pannelli: si trascina per ridimensionare.
class _GapHandle extends StatelessWidget
{
	final Axis axis;
	final ValueChanged<double> onDrag;

	const _GapHandle({required this.axis, required this.onDrag});

	@override
	Widget build(BuildContext context)
	{
		final horizontal = axis == Axis.horizontal;
		return MouseRegion(
			cursor: horizontal ? SystemMouseCursors.resizeColumn : SystemMouseCursors.resizeRow,
			child: GestureDetector(
				behavior: HitTestBehavior.opaque,
				onHorizontalDragUpdate: horizontal ? (d) => onDrag(d.primaryDelta ?? 0) : null,
				onVerticalDragUpdate: horizontal ? null : (d) => onDrag(d.primaryDelta ?? 0),
				child: SizedBox(
					width: horizontal ? AppMetrics.paneGap : null,
					height: horizontal ? null : AppMetrics.paneGap,
				),
			),
		);
	}
}

/// Un pannello: intestazione (shell, cartella, azioni) + terminale.
class PaneView extends ConsumerWidget
{
	final String id;
	final Rect rect;

	const PaneView({super.key, required this.id, required this.rect});

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	void _shellMenu(BuildContext context, WidgetRef ref, Offset position)
	{
		final controller = ref.read(sessionsProvider.notifier);
		showContextActions(context, position, [
			for (final shell in ref.read(shellsProvider)) MenuAction('Restart with ${shell.name}', () => controller.changePaneShell(id, shell)),
		]);
	}

	/// Angolo grande dove il pannello tocca due bordi dell'area, piccolo altrove.
	BorderRadius _radius()
	{
		const eps = 1e-3;
		final left = rect.left < eps;
		final top = rect.top < eps;
		final right = rect.right > 1 - eps;
		final bottom = rect.bottom > 1 - eps;
		Radius corner(bool a, bool b) => Radius.circular(a && b ? AppMetrics.radiusOuter : AppMetrics.radiusInner);
		return BorderRadius.only(
			topLeft: corner(left, top),
			topRight: corner(right, top),
			bottomRight: corner(right, bottom),
			bottomLeft: corner(left, bottom),
		);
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
		final controller = ref.read(sessionsProvider.notifier);
		final active = ref.watch(sessionsProvider.select((s) => s.activePaneId == id));
		final leaf = ref.watch(sessionsProvider.select((s) => s.currentWindow == null ? null : PaneTree.findLeaf(s.currentWindow!.root, id)));
		final terminal = controller.terminalOf(id);
		final radius = _radius();

		return Listener(
			onPointerDown: (_) => controller.focusPane(id),
			child: Container(
				decoration: BoxDecoration(color: p.surface, borderRadius: radius),
				foregroundDecoration: BoxDecoration(
					borderRadius: radius,
					border: Border.all(color: active ? p.accent : p.surface, width: AppMetrics.activeBorderWidth),
				),
				clipBehavior: Clip.antiAlias,
				child: Column(
					crossAxisAlignment: CrossAxisAlignment.stretch,
					children: [
						_header(context, ref, leaf, active),
						Expanded(
							child: terminal == null
								? Center(child: Text('No shell available', style: AppText.body.copyWith(color: p.textSoft)))
								// Ogni terminale si ridisegna da solo, senza coinvolgere gli altri pannelli.
							: RepaintBoundary(child: TerminalPane(session: terminal, onKeyEvent: (node, event) => controller.handleKey(event, paneId: id))),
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

	Widget _header(BuildContext context, WidgetRef ref, PaneLeaf? leaf, bool active)
	{
		final p = context.palette;
		final controller = ref.read(sessionsProvider.notifier);
		final terminal = controller.terminalOf(id);
		final shellName = terminal?.shell.name ?? (leaf == null ? '' : controller.shellOf(leaf)?.name ?? '');

		return SizedBox(
			height: AppMetrics.paneHeaderHeight,
			child: Padding(
				padding: const EdgeInsets.only(left: AppMetrics.space16, right: AppMetrics.space8),
				child: LayoutBuilder(builder: (context, constraints) => Row(
					children: [
						Tooltip(
							message: 'Change shell',
							child: GestureDetector(
								onTapUp: (d) => _shellMenu(context, ref, d.globalPosition),
								child: MouseRegion(
									cursor: SystemMouseCursors.click,
									child: Text(
										shellName,
										style: AppText.caption.copyWith(fontWeight: FontWeight.w700, color: active ? p.accent : p.text),
									),
								),
							),
						),
						const SizedBox(width: AppMetrics.space8),
						Expanded(
							child: terminal == null
								? const SizedBox.shrink()
								: ValueListenableBuilder<String?>(
									valueListenable: terminal.cwd,
									builder: (context, cwd, _) => Text(
										cwd ?? '',
										maxLines: 1,
										overflow: TextOverflow.ellipsis,
										style: AppText.captionLight.copyWith(color: p.textMuted),
									),
								),
						),
						if (terminal != null)
							_RecallChip(
								paneId: id,
								hint: terminal.recallHint,
								compact: constraints.maxWidth < AppMetrics.recallCompactPaneWidth,
							),
						AppIconButton(
							tooltip: 'Split right',
							size: AppMetrics.iconButtonSmall,
							onPressed: () => controller.split(Axis.horizontal, paneId: id),
							child: CustomPaint(size: const Size.square(AppMetrics.iconSize), painter: _SplitIconPainter(p.icon, vertical: true)),
						),
						AppIconButton(
							tooltip: 'Split down',
							size: AppMetrics.iconButtonSmall,
							onPressed: () => controller.split(Axis.vertical, paneId: id),
							child: CustomPaint(size: const Size.square(AppMetrics.iconSize), painter: _SplitIconPainter(p.icon, vertical: false)),
						),
						AppIconButton(
							icon: Icons.close,
							tooltip: 'Close pane',
							size: AppMetrics.iconButtonSmall,
							onPressed: () => controller.closePane(id),
						),
					],
				)),
			),
		);
	}
}

/// Suggerimento "↺ ultimo comando" nell'intestazione di un pannello ripristinato.
/// Clic (o prefisso + r) = inserisce il comando nel prompt, senza eseguirlo.
/// Sparisce quando nel pannello si esegue un nuovo comando.
class _RecallChip extends ConsumerWidget
{
	final String paneId;
	final ValueNotifier<String?> hint;

	/// Pannello stretto: solo l'icona (il comando resta nel tooltip).
	final bool compact;

	const _RecallChip({required this.paneId, required this.hint, required this.compact});

	@override
	Widget build(BuildContext context, WidgetRef ref)
	{
		final p = context.palette;

		return ValueListenableBuilder<String?>(
			valueListenable: hint,
			builder: (context, command, _)
			{
				if (command == null) return const SizedBox.shrink();
				final lines = command.split('\n');
				final preview = lines.length > 1 ? '${lines.first} …' : command;

				return Padding(
					padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space4),
					child: Tooltip(
						message: 'Insert last command (Ctrl+B r)\n$command',
						child: Material(
							color: p.surfaceHigh,
							borderRadius: AppMetrics.borderRadiusSmall,
							clipBehavior: Clip.antiAlias,
							child: InkWell(
								onTap: () => ref.read(sessionsProvider.notifier).recallLastCommand(paneId),
								child: ConstrainedBox(
									constraints: const BoxConstraints(maxWidth: AppMetrics.recallChipMaxWidth),
									child: SizedBox(
										height: AppMetrics.recallChipHeight,
										child: Padding(
											padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space8),
											child: Row(
												mainAxisSize: MainAxisSize.min,
												children: [
													Icon(Icons.history, size: AppMetrics.iconSize - 2, color: p.accent),
													if (!compact) ...[
														const SizedBox(width: AppMetrics.space6),
														Flexible(
															child: Text(
																preview,
																maxLines: 1,
																overflow: TextOverflow.ellipsis,
																style: AppText.mono(AppTextSize.tiny).copyWith(color: p.text),
															),
														),
													],
												],
											),
										),
									),
								),
							),
						),
					),
				);
			},
		);
	}
}

/// Icona "dividi": rettangolo con una linea in mezzo.
class _SplitIconPainter extends CustomPainter
{
	final Color color;
	final bool vertical;

	const _SplitIconPainter(this.color, {required this.vertical});

	@override
	void paint(Canvas canvas, Size size)
	{
		final paint = Paint()
			..color = color
			..style = PaintingStyle.stroke
			..strokeWidth = 1.5;
		final scale = size.width / 16;
		final rect = Rect.fromLTWH(1.75 * scale, 2.75 * scale, 12.5 * scale, 10.5 * scale);
		canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(2.5 * scale)), paint);
		if (vertical)
		{
			canvas.drawLine(Offset(8 * scale, 3 * scale), Offset(8 * scale, 13 * scale), paint);
		}
		else
		{
			canvas.drawLine(Offset(2 * scale, 8 * scale), Offset(14 * scale, 8 * scale), paint);
		}
	}

	@override
	bool shouldRepaint(covariant _SplitIconPainter old) => old.color != color || old.vertical != vertical;
}
