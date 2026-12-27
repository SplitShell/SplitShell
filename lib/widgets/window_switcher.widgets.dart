import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/sessions.controllers.dart';
import 'package:splitshell/models/pane.models.dart';
import 'package:splitshell/models/session.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/palette.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/terminal.widgets.dart';

/// Navigazione veloce (prefisso + w, come `choose-tree` di tmux): tutte le finestre di tutte
/// le sessioni a sinistra, l'anteprima viva di quella selezionata a destra.
class WindowSwitcher extends ConsumerStatefulWidget
{
	const WindowSwitcher({super.key});

	@override
	ConsumerState<WindowSwitcher> createState() => _WindowSwitcherState();
}

class _WindowSwitcherState extends ConsumerState<WindowSwitcher>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	final _search = TextEditingController();
	final _focus = FocusNode();
	final _selectedKey = GlobalKey();

	/// Finestra selezionata (all'apertura quella corrente).
	String? _selectedId;

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void initState()
	{
		super.initState();
		_selectedId = ref.read(sessionsProvider).currentWindow?.id;
		// Il terminale tiene il focus: va preso esplicitamente, altrimenti i tasti vanno alla shell.
		WidgetsBinding.instance.addPostFrameCallback((_)
		{
			if (mounted) _focus.requestFocus();
		});
		_showSelected();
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

	/// Finestre che contengono tutte le parole cercate nel nome della sessione o della finestra.
	List<_Entry> _results(SessionsState state)
	{
		final words = _search.text.toLowerCase().split(' ').where((w) => w.isNotEmpty);
		return [
			for (final session in state.sessions)
				for (final (i, window) in session.windows.indexed)
					if (words.every('${session.name} ${window.name}'.toLowerCase().contains)) _Entry(session, window, i + 1),
		];
	}

	void _close() => ref.read(windowSwitcherProvider.notifier).close();

	void _open(_Entry entry)
	{
		_close();
		ref.read(sessionsProvider.notifier).selectWindow(entry.session.id, entry.window.id);
	}

	void _select(_Entry entry)
	{
		if (entry.window.id == _selectedId) return;
		setState(() => _selectedId = entry.window.id);
	}

	/// Scorre la lista fino alla riga selezionata.
	void _showSelected()
	{
		WidgetsBinding.instance.addPostFrameCallback((_)
		{
			final row = _selectedKey.currentContext;
			if (row == null) return;
			Scrollable.ensureVisible(row, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
			Scrollable.ensureVisible(row, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
		});
	}

	/// Posizione della finestra selezionata. Può sparire (ricerca, shell terminata): si torna alla prima.
	int _selectedIndex(List<_Entry> results) => max(0, results.indexWhere((e) => e.window.id == _selectedId));

	KeyEventResult _onKey(KeyEvent event)
	{
		if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
		final key = event.logicalKey;
		if (key == LogicalKeyboardKey.escape)
		{
			_close();
			return KeyEventResult.handled;
		}

		// Letti ora e non durante il build: due tasti possono arrivare prima che la lista si ridisegni.
		final results = _results(ref.read(sessionsProvider));
		if (results.isEmpty) return KeyEventResult.ignored;
		final selected = _selectedIndex(results);

		if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter)
		{
			_open(results[selected]);
			return KeyEventResult.handled;
		}
		final delta = switch (key)
		{
			LogicalKeyboardKey.arrowDown => 1,
			LogicalKeyboardKey.arrowUp => -1,
			_ => 0,
		};
		if (delta == 0) return KeyEventResult.ignored;
		_select(results[(selected + delta) % results.length]);
		_showSelected();
		return KeyEventResult.handled;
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
		final state = ref.watch(sessionsProvider);
		final results = _results(state);
		final selected = _selectedIndex(results);

		return Focus(
			onKeyEvent: (node, event) => _onKey(event),
			child: Container(
				constraints: const BoxConstraints(maxWidth: AppMetrics.switcherMaxWidth, maxHeight: AppMetrics.switcherMaxHeight),
				padding: const EdgeInsets.all(AppMetrics.space8),
				decoration: BoxDecoration(
					color: p.surfaceRaised,
					borderRadius: BorderRadius.circular(AppMetrics.radiusPopover),
					boxShadow: [BoxShadow(color: p.shadow, blurRadius: 50, offset: const Offset(0, 18))],
				),
				child: Row(
					crossAxisAlignment: CrossAxisAlignment.stretch,
					children: [
						SizedBox(width: AppMetrics.switcherListWidth, child: _list(p, state, results, selected)),
						const SizedBox(width: AppMetrics.space8),
						Expanded(child: results.isEmpty ? const SizedBox.shrink() : _preview(p, state, results[selected])),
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

	Widget _list(AppPalette p, SessionsState state, List<_Entry> results, int selected)
	{
		return Column(
			crossAxisAlignment: CrossAxisAlignment.stretch,
			children: [
				TextField(
					controller: _search,
					focusNode: _focus,
					autofocus: true,
					onChanged: (_)
					{
						// Nuova ricerca: si riparte dal primo risultato.
						setState(() => _selectedId = null);
						_showSelected();
					},
					style: AppText.body.copyWith(color: p.text),
					decoration: InputDecoration(
						hintText: 'Go to window',
						fillColor: p.background,
						enabledBorder: const OutlineInputBorder(borderRadius: AppMetrics.borderRadiusControl, borderSide: BorderSide.none),
					),
				),
				const SizedBox(height: AppMetrics.space6),
				Expanded(
					child: results.isEmpty
						? Padding(
							padding: const EdgeInsets.all(AppMetrics.space12),
							child: Text('No windows found.', style: AppText.body.copyWith(color: p.textSoft)),
						)
						: SingleChildScrollView(
							child: Column(
								crossAxisAlignment: CrossAxisAlignment.stretch,
								children: [
									for (final (i, entry) in results.indexed) ...[
										if (i == 0 || results[i - 1].session.id != entry.session.id) _sessionTitle(p, state, entry.session),
										_row(p, state, entry, i == selected),
									],
								],
							),
						),
				),
				Padding(
					padding: const EdgeInsets.fromLTRB(AppMetrics.space10, AppMetrics.space6, AppMetrics.space10, AppMetrics.space4),
					child: Text('↑↓ select  ·  Enter open  ·  Esc close', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(color: p.textMuted)),
				),
			],
		);
	}

	Widget _sessionTitle(AppPalette p, SessionsState state, TermSession session)
	{
		final running = state.running.contains(session.id);
		return Padding(
			padding: const EdgeInsets.fromLTRB(AppMetrics.space10, AppMetrics.space10, AppMetrics.space10, AppMetrics.space4),
			child: Row(
				children: [
					Container(
						width: AppMetrics.space8,
						height: AppMetrics.space8,
						decoration: BoxDecoration(shape: BoxShape.circle, color: running ? p.accent : p.idle),
					),
					const SizedBox(width: AppMetrics.space8),
					Expanded(
						child: Text(session.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: p.textSoft, fontWeight: FontWeight.w700)),
					),
					if (!running) Text('stopped', style: AppText.small.copyWith(color: p.textMuted)),
				],
			),
		);
	}

	Widget _row(AppPalette p, SessionsState state, _Entry entry, bool selected)
	{
		final current = state.currentWindow?.id == entry.window.id;
		final panes = entry.window.paneIds.length;

		return Padding(
			key: selected ? _selectedKey : null,
			padding: const EdgeInsets.only(bottom: AppMetrics.space2),
			child: Material(
				color: selected ? p.surfaceHigh : p.surfaceRaised,
				borderRadius: AppMetrics.borderRadiusControl,
				clipBehavior: Clip.antiAlias,
				// onHover (non onEnter): lo scorrimento con le frecce non deve cambiare la selezione.
				child: MouseRegion(
					onHover: (_) => _select(entry),
					child: InkWell(
						onTap: () => _open(entry),
						child: Padding(
							padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space12, vertical: AppMetrics.space8),
							child: Row(
								children: [
									Text('${entry.number}:', style: AppText.body.copyWith(color: selected ? p.accent : p.textMuted)),
									const SizedBox(width: AppMetrics.space4),
									Expanded(
										child: Text(
											entry.window.name,
											maxLines: 1,
											overflow: TextOverflow.ellipsis,
											style: AppText.body.copyWith(color: selected ? p.textStrong : p.text),
										),
									),
									Text(
										current ? 'current' : (panes == 1 ? '1 pane' : '$panes panes'),
										style: AppText.small.copyWith(color: current ? p.accent : p.textMuted),
									),
								],
							),
						),
					),
				),
			),
		);
	}

	/// La finestra in miniatura, con le stesse proporzioni dell'area dei pannelli.
	Widget _preview(AppPalette p, SessionsState state, _Entry entry)
	{
		final viewport = ref.read(sessionsProvider.notifier).viewport;
		final rects = PaneTree.layout(entry.window.root);

		return Container(
			padding: const EdgeInsets.all(AppMetrics.space8),
			decoration: BoxDecoration(color: p.background, borderRadius: AppMetrics.borderRadiusControl),
			child: Center(
				child: AspectRatio(
					aspectRatio: viewport.aspectRatio,
					child: LayoutBuilder(builder: (context, constraints)
					{
						final size = constraints.biggest;
						return Stack(
							children: [
								for (final MapEntry(key: id, value: rect) in rects.entries)
									Positioned.fromRect(
										key: ValueKey(id),
										rect: Rect.fromLTRB(rect.left * size.width, rect.top * size.height, rect.right * size.width, rect.bottom * size.height).deflate(AppMetrics.space2),
										child: _pane(p, PaneTree.findLeaf(entry.window.root, id)!, id == entry.window.activePaneId),
									),
							],
						);
					}),
				),
			),
		);
	}

	Widget _pane(AppPalette p, PaneLeaf leaf, bool active)
	{
		final controller = ref.read(sessionsProvider.notifier);
		final session = controller.terminalOf(leaf.id);

		return Container(
			padding: const EdgeInsets.all(AppMetrics.space6),
			clipBehavior: Clip.antiAlias,
			decoration: BoxDecoration(color: p.termBackground, borderRadius: AppMetrics.borderRadiusSmall),
			foregroundDecoration: BoxDecoration(
				borderRadius: AppMetrics.borderRadiusSmall,
				border: Border.all(color: active ? p.accent : p.borderSoft, width: AppMetrics.borderWidth),
			),
			child: session != null ? TerminalPreview(terminal: session.terminal) : _stoppedPane(p, leaf, controller.shellOf(leaf)?.name),
		);
	}

	/// Sessione ferma: non c'è un terminale da mostrare, si dice cosa si riaprirà.
	Widget _stoppedPane(AppPalette p, PaneLeaf leaf, String? shellName)
	{
		return SingleChildScrollView(
			physics: const NeverScrollableScrollPhysics(),
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.start,
				children: [
					Text(shellName ?? 'No shell available', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: p.textSoft)),
					if (leaf.cwd != null) Text(leaf.cwd!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.codeSmall.copyWith(color: p.textMuted)),
					if (leaf.lastCommand != null) Text('↺ ${leaf.lastCommand!.split('\n').first}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.codeSmall.copyWith(color: p.text)),
				],
			),
		);
	}
}

/// Una riga della lista: finestra, la sua sessione e il suo numero (Ctrl+B 1…9).
class _Entry
{
	final TermSession session;
	final TermWindow window;
	final int number;

	const _Entry(this.session, this.window, this.number);
}
