import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xterm/xterm.dart';

import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/models/terminal_session.models.dart';
import 'package:splitshell/services/alt_code.services.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/terminal.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';

TerminalStyle _terminalStyle(String fontFamily, double fontSize)
{
	return TerminalStyle(fontFamily: fontFamily, fontFamilyFallback: [AppFonts.mono, ...AppFonts.monoFallback], fontSize: fontSize);
}

/// Mostra una [TerminalSession]. La shell vive nella sessione, non nel widget.
class TerminalPane extends ConsumerStatefulWidget
{
	final TerminalSession session;

	/// Riceve i tasti prima della shell (per le scorciatoie dell'app).
	final FocusOnKeyEventCallback? onKeyEvent;

	const TerminalPane({super.key, required this.session, this.onKeyEvent});

	@override
	ConsumerState<TerminalPane> createState() => _TerminalPaneState();
}

class _TerminalPaneState extends ConsumerState<TerminalPane>
{
	final _view = GlobalKey<TerminalViewState>();
	final _altCode = AltCodeComposer();

	/// Su Linux i terminali incollano con Ctrl+Shift+V: vale insieme a Ctrl+V.
	static final _shortcuts = {
		...defaultTerminalShortcuts,
		if (Utils.isLinux)
			const SingleActivator(LogicalKeyboardKey.keyV, control: true, shift: true): const PasteTextIntent(SelectionChangedCause.keyboard),
	};

	TerminalSession get session => widget.session;

	/// Ricorda su quale cella è il mouse, prima che la rotellina arrivi al programma nel terminale.
	void _trackPointer(PointerEvent event)
	{
		final render = _view.currentState?.renderTerminal;
		if (render == null) return;
		session.wheel.pointerCell = render.getCellOffset(render.globalToLocal(event.position));
	}

	/// Prima i codici ALT di Windows (es. ALT+126 = `~`), poi le scorciatoie dell'app.
	KeyEventResult _onKey(FocusNode node, KeyEvent event)
	{
		final text = Utils.isWindows ? _altCode.handle(event) : null;
		if (text == null) return widget.onKeyEvent?.call(node, event) ?? KeyEventResult.ignored;
		if (text.isNotEmpty) session.terminal.textInput(text);
		return KeyEventResult.handled;
	}

	@override
	Widget build(BuildContext context)
	{
		final fontFamily = ref.watch(settingsProvider.select((s) => s.fontFamily));
		final fontSize = ref.watch(settingsProvider.select((s) => s.fontSize));

		return Listener(
			onPointerSignal: _trackPointer,
			onPointerPanZoomStart: _trackPointer,
			child: TerminalView(
				session.terminal,
				key: _view,
				controller: session.controller,
				focusNode: session.focusNode,
				theme: terminalThemeFrom(context.palette),
				padding: const EdgeInsets.fromLTRB(AppMetrics.space16, AppMetrics.space4, AppMetrics.space16, AppMetrics.space14),
				textStyle: _terminalStyle(fontFamily, fontSize),
				// Desktop: legge i caratteri direttamente dai tasti (il canale di input testo non riceve le lettere).
				hardwareKeyboardOnly: true,
				shortcuts: _shortcuts,
				onKeyEvent: _onKey,
				onSecondaryTapDown: _onSecondaryTap,
			),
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

/// Miniatura viva di un terminale: stesso contenuto, rimpicciolito per stare nello spazio.
/// Non riceve tasti né clic e non cambia la dimensione della shell ([TerminalView.autoResize] spento).
class TerminalPreview extends ConsumerStatefulWidget
{
	final Terminal terminal;

	const TerminalPreview({super.key, required this.terminal});

	@override
	ConsumerState<TerminalPreview> createState() => _TerminalPreviewState();
}

class _TerminalPreviewState extends ConsumerState<TerminalPreview>
{
	late (int, int) _size = _currentSize;

	(int, int) get _currentSize => (widget.terminal.viewWidth, widget.terminal.viewHeight);

	@override
	void initState()
	{
		super.initState();
		widget.terminal.addListener(_onOutput);
	}

	@override
	void dispose()
	{
		widget.terminal.removeListener(_onOutput);
		super.dispose();
	}

	/// Il testo si ridisegna da solo: serve ricostruire solo se il terminale vero ha cambiato dimensione.
	void _onOutput()
	{
		if (mounted && _size != _currentSize) setState(() => _size = _currentSize);
	}

	@override
	Widget build(BuildContext context)
	{
		final style = _terminalStyle(ref.watch(settingsProvider.select((s) => s.fontFamily)), ref.watch(settingsProvider.select((s) => s.fontSize)));
		final cell = _cellSize(style);
		final (columns, rows) = _size;

		return IgnorePointer(
			child: FittedBox(
				alignment: Alignment.topLeft,
				child: SizedBox(
					width: columns * cell.width,
					height: rows * cell.height,
					child: TerminalView(
						widget.terminal,
						theme: terminalThemeFrom(context.palette),
						textStyle: style,
						textScaler: TextScaler.noScaling,
						autoResize: false,
						readOnly: true,
						hardwareKeyboardOnly: true,
					),
				),
			),
		);
	}

	/// Misura di un carattere, calcolata come fa xterm.
	static Size _cellSize(TerminalStyle style)
	{
		const sample = 'mmmmmmmmmm';
		final painter = TextPainter(text: TextSpan(text: sample, style: style.toTextStyle()), textDirection: TextDirection.ltr)..layout();
		final size = Size(painter.width / sample.length, painter.height);
		painter.dispose();
		return size;
	}
}
