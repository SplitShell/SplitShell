import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xterm/xterm.dart';

import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/models/terminal_session.models.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/terminal.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';

/// Mostra una [TerminalSession]. La shell vive nella sessione, non nel widget.
class TerminalPane extends ConsumerWidget
{
	final TerminalSession session;

	/// Riceve i tasti prima della shell (per le scorciatoie dell'app).
	final FocusOnKeyEventCallback? onKeyEvent;

	const TerminalPane({super.key, required this.session, this.onKeyEvent});

	@override
	Widget build(BuildContext context, WidgetRef ref)
	{
		final fontFamily = ref.watch(settingsProvider.select((s) => s.fontFamily));
		final fontSize = ref.watch(settingsProvider.select((s) => s.fontSize));

		return TerminalView(
			session.terminal,
			controller: session.controller,
			focusNode: session.focusNode,
			theme: terminalThemeFrom(context.palette),
			padding: const EdgeInsets.fromLTRB(AppMetrics.space16, AppMetrics.space4, AppMetrics.space16, AppMetrics.space14),
			textStyle: TerminalStyle(
				fontFamily: fontFamily,
				fontFamilyFallback: [AppFonts.mono, ...AppFonts.monoFallback],
				fontSize: fontSize,
			),
			// Desktop: legge i caratteri direttamente dai tasti (il canale di input testo non riceve le lettere).
			hardwareKeyboardOnly: true,
			onKeyEvent: onKeyEvent,
			onSecondaryTapDown: _onSecondaryTap,
		);
	}

	/// Tasto destro: copia se c'è una selezione, altrimenti incolla.
	Future<void> _onSecondaryTap(TapDownDetails details, CellOffset offset) async
	{
		final selection = session.controller.selection;
		if (selection != null)
		{
			final text = session.terminal.buffer.getText(selection);
			session.controller.clearSelection();
			await Clipboard.setData(ClipboardData(text: text));
			return;
		}

		final data = await Clipboard.getData(Clipboard.kTextPlain);
		final text = data?.text;
		if (text != null) session.terminal.paste(text);
	}
}
