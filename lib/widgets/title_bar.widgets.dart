import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart' show DragToMoveArea;

import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/services/window.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/controls.widgets.dart';

/// Barra in alto: logo, sezioni e pulsanti della finestra. Trascinabile.
class TitleBar extends ConsumerWidget
{
	/// Versione sospesa sopra i terminali (modalità Focus).
	final bool floating;

	const TitleBar({super.key, this.floating = false});

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context, WidgetRef ref)
	{
		final section = ref.watch(sectionProvider);

		// La zona trascinabile copre solo logo e spazio vuoto: attorno ai pulsanti
		// il doppio clic (ingrandisci) farebbe aspettare 300 ms a ogni clic.
		final bar = SizedBox(
			height: AppMetrics.headerHeight,
			child: Row(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					SizedBox(
						width: AppMetrics.brandWidth - AppMetrics.iconButton + AppMetrics.space14,
						child: _dragArea(_brand(context)),
					),
					SizedBox(width: AppMetrics.iconButton, child: Center(child: _sidebarToggle(ref, section))),
					const SizedBox(width: AppMetrics.space20),
					for (final s in AppSection.values) ...[
						Center(child: _sectionTab(context, ref, s, s == section)),
						const SizedBox(width: AppMetrics.space6),
					],
					Expanded(child: _dragArea(const SizedBox.expand())),
					if (section == AppSection.sessions) Center(child: _focusToggle(ref)),
					const SizedBox(width: AppMetrics.space8),
					if (AppWindow.isReady) ..._windowButtons(context),
				],
			),
		);

		return floating ? FloatingCard(child: bar) : bar;
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- UI-SECTIONS ---------- //
	// --------------------------------- //
	// --------------------------------- //

	Widget _brand(BuildContext context)
	{
		final p = context.palette;
		return Row(
			children: [
				const SizedBox(width: AppMetrics.space14),
				const LogoMark(),
				const SizedBox(width: AppMetrics.space10),
				// Flexible: il nome non deve mai sforare la colonna (font diversi, testo grande).
				Flexible(child: Text('SplitShell', maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: AppText.brand.copyWith(color: p.text))),
			],
		);
	}

	/// Mostra/nasconde la colonna di sinistra (Sessions e Saved commands).
	Widget _sidebarToggle(WidgetRef ref, AppSection section)
	{
		final settings = ref.read(settingsProvider.notifier);
		final (collapsed, label, toggle) = switch (section)
		{
			AppSection.sessions => (
				ref.watch(settingsProvider.select((s) => s.sessionsSidebarCollapsed)),
				'sessions',
				() => settings.update((s) => s.copyWith(sessionsSidebarCollapsed: !s.sessionsSidebarCollapsed)),
			),
			AppSection.commands => (
				ref.watch(settingsProvider.select((s) => s.collectionsCollapsed)),
				'collections',
				() => settings.update((s) => s.copyWith(collectionsCollapsed: !s.collectionsCollapsed)),
			),
			AppSection.settings => (false, '', null),
		};
		// In modalità Focus la colonna delle sessioni è comunque nascosta.
		final focusHidesIt = section == AppSection.sessions && ref.watch(focusModeProvider);
		if (toggle == null || focusHidesIt) return const SizedBox.shrink();

		return AppIconButton(
			icon: collapsed ? Icons.view_sidebar_outlined : Icons.vertical_split_outlined,
			tooltip: collapsed ? 'Show $label' : 'Hide $label',
			onPressed: toggle,
		);
	}

	/// Modalità Focus: solo i terminali (anche F11 o prefisso + f).
	Widget _focusToggle(WidgetRef ref)
	{
		final focus = ref.watch(focusModeProvider);
		return AppIconButton(
			icon: focus ? Icons.close_fullscreen : Icons.open_in_full,
			tooltip: focus ? 'Exit focus mode (F11)' : 'Focus mode (F11)',
			onPressed: () => ref.read(focusModeProvider.notifier).toggle(),
		);
	}

	Widget _sectionTab(BuildContext context, WidgetRef ref, AppSection section, bool selected)
	{
		final p = context.palette;
		return TextButton(
			onPressed: () => ref.read(sectionProvider.notifier).go(section),
			style: TextButton.styleFrom(
				backgroundColor: selected ? p.surfaceRaised : Colors.transparent,
				foregroundColor: selected ? p.textStrong : p.textMuted,
				padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space24),
				minimumSize: const Size(0, AppMetrics.sectionTabHeight),
				fixedSize: const Size.fromHeight(AppMetrics.sectionTabHeight),
				shape: const RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusSmall),
				textStyle: AppText.sectionTab,
			),
			child: Text(section.label.toUpperCase()),
		);
	}

	/// Zona che trascina la finestra (doppio clic = ingrandisci). Mai attorno a pulsanti.
	Widget _dragArea(Widget child) => AppWindow.isReady ? DragToMoveArea(child: child) : child;

	List<Widget> _windowButtons(BuildContext context)
	{
		final p = context.palette;
		return [
			_WindowButton(tooltip: 'Minimize', onPressed: AppWindow.minimize, painter: _MinimizePainter(p.icon)),
			ValueListenableBuilder<bool>(
				valueListenable: AppWindow.maximized,
				builder: (context, maximized, _) => _WindowButton(
					tooltip: maximized ? 'Restore' : 'Maximize',
					onPressed: AppWindow.toggleMaximize,
					painter: _MaximizePainter(p.icon, restore: maximized),
				),
			),
			_WindowButton(
				tooltip: 'Close',
				onPressed: () => AppWindow.onCloseRequested?.call(),
				painter: _ClosePainter(p.icon),
				hoverColor: p.danger.withValues(alpha: 0.35),
			),
		];
	}
}

/// Pulsante della finestra (riduci, ingrandisci, chiudi).
class _WindowButton extends StatelessWidget
{
	final String tooltip;
	final VoidCallback onPressed;
	final CustomPainter painter;
	final Color? hoverColor;

	const _WindowButton({required this.tooltip, required this.onPressed, required this.painter, this.hoverColor});

	@override
	Widget build(BuildContext context)
	{
		return Tooltip(
			message: tooltip,
			child: InkWell(
				onTap: onPressed,
				hoverColor: hoverColor,
				child: SizedBox(
					width: AppMetrics.windowButtonWidth,
					height: AppMetrics.headerHeight,
					child: CustomPaint(painter: painter),
				),
			),
		);
	}
}

// --------------------------- //
// --------------------------- //
// ---------- UTILS ---------- //
// --------------------------- //
// --------------------------- //

Paint _stroke(Color color) => Paint()
	..color = color
	..style = PaintingStyle.stroke
	..strokeWidth = 1;

class _MinimizePainter extends CustomPainter
{
	final Color color;

	const _MinimizePainter(this.color);

	@override
	void paint(Canvas canvas, Size size)
	{
		final c = size.center(Offset.zero);
		canvas.drawLine(c + const Offset(-5, 0.5), c + const Offset(5, 0.5), _stroke(color));
	}

	@override
	bool shouldRepaint(covariant _MinimizePainter old) => old.color != color;
}

class _MaximizePainter extends CustomPainter
{
	final Color color;
	final bool restore;

	const _MaximizePainter(this.color, {required this.restore});

	@override
	void paint(Canvas canvas, Size size)
	{
		final c = size.center(Offset.zero);
		final paint = _stroke(color);
		if (!restore)
		{
			canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 9, height: 9), const Radius.circular(1.5)), paint);
			return;
		}
		canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c + const Offset(-1.5, 1.5), width: 8, height: 8), const Radius.circular(1.5)), paint);
		canvas.drawPath(
			Path()
				..moveTo(c.dx - 3, c.dy - 4.5)
				..lineTo(c.dx + 4.5, c.dy - 4.5)
				..lineTo(c.dx + 4.5, c.dy + 3),
			paint,
		);
	}

	@override
	bool shouldRepaint(covariant _MaximizePainter old) => old.color != color || old.restore != restore;
}

class _ClosePainter extends CustomPainter
{
	final Color color;

	const _ClosePainter(this.color);

	@override
	void paint(Canvas canvas, Size size)
	{
		final c = size.center(Offset.zero);
		final paint = _stroke(color);
		canvas.drawLine(c + const Offset(-4.5, -4.5), c + const Offset(4.5, 4.5), paint);
		canvas.drawLine(c + const Offset(4.5, -4.5), c + const Offset(-4.5, 4.5), paint);
	}

	@override
	bool shouldRepaint(covariant _ClosePainter old) => old.color != color;
}
