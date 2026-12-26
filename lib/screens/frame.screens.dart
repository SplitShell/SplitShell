import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart' show DragToResizeArea;

import 'package:splitshell/controllers/app.controllers.dart';
import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/services/window.services.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/widgets/reveal_overlay.widgets.dart';
import 'package:splitshell/widgets/title_bar.widgets.dart';
import 'package:splitshell/screens/commands.screens.dart';
import 'package:splitshell/screens/sessions.screens.dart';
import 'package:splitshell/screens/settings.screens.dart';

/// Cornice dell'app: barra del titolo + le tre sezioni.
/// Le sezioni restano vive (IndexedStack), così i terminali non si fermano.
class FrameScreen extends ConsumerStatefulWidget
{
	const FrameScreen({super.key});

	@override
	ConsumerState<FrameScreen> createState() => _FrameScreenState();
}

class _FrameScreenState extends ConsumerState<FrameScreen>
{
	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void initState()
	{
		super.initState();
		if (!AppWindow.isReady) return;

		final lifecycle = ref.read(appLifecycleProvider);
		lifecycle.attach();
		// Il menu dell'icona elenca le sessioni: si aggiorna quando cambiano.
		ref.listenManual(
			sessionsProvider.select((s) => [for (final x in s.sessions) '${x.id}:${x.name}'].join('|')),
			(previous, next) => lifecycle.updateTrayMenu(),
		);
	}

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		final section = ref.watch(sectionProvider);
		// Modalità Focus (solo in Sessions): niente barra in alto, compare dal bordo superiore.
		final focus = section == AppSection.sessions && ref.watch(focusModeProvider);

		final content = Scaffold(
			body: Stack(
				children: [
					Positioned.fill(
						child: Column(
							crossAxisAlignment: CrossAxisAlignment.stretch,
							children: [
								if (!focus) const TitleBar(),
								Expanded(
									child: IndexedStack(
										index: section.index,
										children: const [
											SessionsScreen(),
											CommandsScreen(),
											SettingsScreen(),
										],
									),
								),
							],
						),
					),
					if (focus)
						const Positioned(
							top: 0,
							left: AppMetrics.pagePadding,
							right: AppMetrics.pagePadding,
							child: RevealOverlay(fromTop: true, child: TitleBar(floating: true)),
						),
				],
			),
		);

		return AppWindow.isReady ? DragToResizeArea(child: content) : content;
	}
}
