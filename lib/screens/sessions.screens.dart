import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/command_palette.widgets.dart';
import 'package:splitshell/widgets/pane_tree.widgets.dart';
import 'package:splitshell/widgets/reveal_overlay.widgets.dart';
import 'package:splitshell/widgets/sessions_sidebar.widgets.dart';
import 'package:splitshell/widgets/status_bar.widgets.dart';
import 'package:splitshell/widgets/window_switcher.widgets.dart';

/// Sezione "Sessions": sessioni, finestre e pannelli di terminale.
/// Le finestre sono nella barra di stato in basso (stile tmux).
/// In modalità Focus restano solo i terminali: la barra di stato compare
/// portando il mouse sul bordo in basso (la barra in alto, sul bordo in alto: vedi FrameScreen).
class SessionsScreen extends ConsumerWidget
{
	const SessionsScreen({super.key});

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context, WidgetRef ref)
	{
		final focus = ref.watch(focusModeProvider);
		final collapsed = ref.watch(settingsProvider.select((s) => s.sessionsSidebarCollapsed));
		final paletteOpen = ref.watch(commandPaletteProvider);
		final switcherOpen = ref.watch(windowSwitcherProvider);

		// Palette o navigazione chiusa (e non sostituita dall'altra): il focus torna al pannello attivo.
		void onOverlay(bool? previous, bool open)
		{
			if (previous != true || open) return;
			if (ref.read(commandPaletteProvider) || ref.read(windowSwitcherProvider)) return;
			ref.read(sessionsProvider.notifier).refocus();
		}
		ref.listen(commandPaletteProvider, onOverlay);
		ref.listen(windowSwitcherProvider, onOverlay);

		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				Expanded(
					child: Stack(
						children: [
							Positioned.fill(
								child: Padding(
									// In modalità Focus non ci sono barre: margine anche sopra e sotto.
									padding: focus
										? const EdgeInsets.all(AppMetrics.pagePadding)
										: const EdgeInsets.symmetric(horizontal: AppMetrics.pagePadding),
									child: Row(
										crossAxisAlignment: CrossAxisAlignment.stretch,
										children: [
											if (!focus && !collapsed) ...[
												const SizedBox(width: AppMetrics.sessionsSidebarWidth, child: SessionsSidebar()),
												const SizedBox(width: AppMetrics.space12),
											],
											Expanded(
												child: Stack(
													children: [
														Positioned.fill(child: _paneArea(context, ref)),
														if (paletteOpen) ..._palette(ref),
														if (switcherOpen) ..._switcher(ref),
													],
												),
											),
										],
									),
								),
							),
							// Sul bordo in basso della finestra (margine compreso): facile da raggiungere col mouse.
							if (focus)
								const Positioned(
									left: AppMetrics.pagePadding,
									right: AppMetrics.pagePadding,
									bottom: 0,
									child: RevealOverlay(fromTop: false, child: StatusBar(floating: true)),
								),
						],
					),
				),
				if (!focus) const StatusBar(),
			],
		);
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- UI-SECTIONS ---------- //
	// --------------------------------- //
	// --------------------------------- //

	Widget _paneArea(BuildContext context, WidgetRef ref)
	{
		final window = ref.watch(sessionsProvider.select((s) => s.currentWindow));
		return LayoutBuilder(builder: (context, constraints)
		{
			ref.read(sessionsProvider.notifier).setViewport(constraints.biggest);
			if (window == null)
			{
				return Center(child: Text('No open sessions', style: AppText.body.copyWith(color: context.palette.textSoft)));
			}
			return PaneArea(key: ValueKey(window.id), window: window);
		});
	}

	/// Sfondo trasparente sotto una finestra sospesa: la chiude al clic.
	Widget _barrier(VoidCallback onTap)
	{
		return Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap));
	}

	/// Navigazione veloce (prefisso + w) al centro dell'area dei pannelli.
	List<Widget> _switcher(WidgetRef ref)
	{
		return [
			_barrier(() => ref.read(windowSwitcherProvider.notifier).close()),
			const Positioned.fill(
				child: Padding(
					padding: EdgeInsets.all(AppMetrics.space12),
					child: Center(child: WindowSwitcher()),
				),
			),
		];
	}

	/// Palette Ctrl+K centrata in alto.
	List<Widget> _palette(WidgetRef ref)
	{
		return [
			_barrier(() => ref.read(commandPaletteProvider.notifier).close()),
			const Positioned(
				top: AppMetrics.space8,
				left: 0,
				right: 0,
				child: Align(alignment: Alignment.topCenter, child: CommandPalette()),
			),
		];
	}
}
