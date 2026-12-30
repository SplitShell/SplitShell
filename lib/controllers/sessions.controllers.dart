import 'dart:async';
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:splitshell/models/pane.models.dart';
import 'package:splitshell/models/session.models.dart';
import 'package:splitshell/models/settings.models.dart';
import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/models/terminal_session.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/services/process.services.dart';
import 'package:splitshell/services/prompt.services.dart';
import 'package:splitshell/services/storage.services.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/services/window.services.dart';
import 'package:splitshell/controllers/navigation.controllers.dart';
import 'package:splitshell/controllers/settings.controllers.dart';
import 'package:splitshell/controllers/shells.controllers.dart';

/// Sessioni salvate lette all'avvio (in main, prima di aprire la finestra).
final initialSessionsProvider = Provider<Object?>((ref) => null);

final sessionsProvider = NotifierProvider<SessionsController, SessionsState>(SessionsController.new);

/// Sessioni -> finestre -> pannelli, e le shell vive di ogni pannello.
/// Le sessioni non avviate ("stopped") non hanno shell: partono quando si aprono.
class SessionsController extends Notifier<SessionsState>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	static const fileName = 'sessions.json';
	static const minRatio = 0.1;
	static const _prefixTimeout = Duration(seconds: 2);

	final _terminals = <String, TerminalSession>{};
	Timer? _saveTimer;
	Timer? _prefixTimer;
	bool _prefixActive = false;

	/// Tasto premuto dopo il prefisso e non ancora rilasciato: le sue ripetizioni non vanno alla shell.
	LogicalKeyboardKey? _heldKey;

	/// Dimensione dell'area dei pannelli in pixel (aggiornata dalla UI).
	Size _viewport = const Size(16, 9);

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	SessionsState build()
	{
		ref.onDispose(()
		{
			_saveTimer?.cancel();
			_prefixTimer?.cancel();
			for (final t in _terminals.values) t.dispose();
			_terminals.clear();
		});

		// Alla creazione (previous == null) non c'è niente da salvare.
		listenSelf((previous, next)
		{
			if (previous != null) _scheduleSave();
		});
		ref.listen(settingsProvider.select((s) => s.copyOnSelect), (previous, next)
		{
			for (final t in _terminals.values) t.copyOnSelect = next;
		});
		// "Remember last command" spento: si cancellano subito tutti gli ultimi comandi salvati.
		ref.listen(settingsProvider.select((s) => s.rememberLastCommand), (previous, next)
		{
			if (previous == true && !next) clearLastCommands();
		});

		final settings = ref.read(settingsProvider);
		var initial = settings.startupMode == StartupMode.lastSessions
			? SessionsState.fromJson(ref.read(initialSessionsProvider))
			: const SessionsState();

		if (initial.sessions.isEmpty)
		{
			final session = TermSession.create('main');
			initial = SessionsState(sessions: [session], currentId: session.id);
		}

		initial = _start(initial, initial.currentId!);
		_requestFocus(initial.activePaneId);
		return initial;
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- QUERIES ---------- //
	// ----------------------------- //
	// ----------------------------- //

	TerminalSession? terminalOf(String paneId) => _terminals[paneId];

	/// Shell di un pannello (anche se non avviato).
	ShellInfo? shellOf(PaneLeaf leaf) => findShell(ref.read(shellsProvider), leaf.shellId) ?? ref.read(defaultShellProvider);

	/// Dimensione dell'area dei pannelli (per le proporzioni dell'anteprima).
	Size get viewport => _viewport;

	bool isRunning(String sessionId) => state.running.contains(sessionId);

	/// Pannelli in cui sta girando un comando.
	List<String> busyPanes()
	{
		final busy = <String>[];
		for (final entry in _terminals.entries)
		{
			final pid = entry.value.pid;
			if (pid != null && ProcessService.hasRunningCommand(pid)) busy.add(entry.key);
		}
		return busy;
	}

	// ------------------------------ //
	// ------------------------------ //
	// ---------- SESSIONS ---------- //
	// ------------------------------ //
	// ------------------------------ //

	void selectSession(String id)
	{
		if (!state.sessions.any((s) => s.id == id)) return;
		var next = state.copyWith(currentId: () => id);
		next = _start(next, id);
		state = next;
		_requestFocus(state.activePaneId);
	}

	void newSession()
	{
		final session = TermSession.create(_uniqueName('session', state.sessions.map((s) => s.name)), cwd: _defaultCwd());
		var next = state.copyWith(sessions: [...state.sessions, session], currentId: () => session.id);
		next = _start(next, session.id);
		state = next;
		_requestFocus(state.activePaneId);
	}

	void renameSession(String id, String name)
	{
		final session = _session(id);
		if (session == null || name.trim().isEmpty) return;
		state = state.withSession(session.copyWith(name: name.trim()));
	}

	/// Ferma le shell della sessione (resta salvata, riparte quando la si apre).
	void stopSession(String id)
	{
		final session = _session(id);
		if (session == null) return;
		// Prima di chiudere le shell si ricordano cartelle e ultimi comandi.
		state = _snapshot();
		for (final paneId in session.paneIds) _terminals.remove(paneId)?.dispose();
		state = state.copyWith(running: {...state.running}..remove(id));
	}

	void startSession(String id)
	{
		state = _start(state, id);
	}

	void deleteSession(String id)
	{
		stopSession(id);
		final remaining = state.sessions.where((s) => s.id != id).toList();
		if (remaining.isEmpty)
		{
			final session = TermSession.create('main', cwd: _defaultCwd());
			state = _start(SessionsState(sessions: [session], currentId: session.id, running: state.running), session.id);
			_requestFocus(state.activePaneId);
			return;
		}

		var next = state.copyWith(sessions: remaining);
		if (state.currentId == id)
		{
			next = next.copyWith(currentId: () => remaining.first.id);
			next = _start(next, remaining.first.id);
		}
		state = next;
		_requestFocus(state.activePaneId);
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- WINDOWS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	void selectWindow(String sessionId, String windowId)
	{
		final session = _session(sessionId);
		if (session == null || !session.windows.any((w) => w.id == windowId)) return;
		var next = state.withSession(session.copyWith(activeWindowId: windowId)).copyWith(currentId: () => sessionId);
		next = _start(next, sessionId);
		state = next;
		_requestFocus(state.activePaneId);
	}

	/// Nuova finestra nella sessione corrente. Restituisce l'id del suo pannello.
	String? newWindow({ShellInfo? shell, String? name})
	{
		final session = state.current;
		if (session == null) return null;

		final window = TermWindow.single(
			name ?? _uniqueName('window', session.windows.map((w) => w.name)),
			shellId: shell?.id ?? '',
			cwd: _defaultCwd(),
		);
		state = state.withSession(session.copyWith(windows: [...session.windows, window], activeWindowId: window.id));
		_ensureTerminals(window.root);
		_requestFocus(window.activePaneId);
		return window.activePaneId;
	}

	void renameWindow(String sessionId, String windowId, String name)
	{
		final session = _session(sessionId);
		final window = session?.windows.where((w) => w.id == windowId).firstOrNull;
		if (session == null || window == null || name.trim().isEmpty) return;
		state = state.withSession(session.withWindow(window.copyWith(name: name.trim())));
	}

	/// Sposta una sessione (trascinata nella colonna). [newIndex] = posizione finale (`onReorderItem`).
	void moveSession(int oldIndex, int newIndex)
	{
		final sessions = _moved(state.sessions, oldIndex, newIndex);
		if (sessions != null) state = state.copyWith(sessions: sessions);
	}

	/// Sposta una finestra della sessione [sessionId] (colonna o barra in basso).
	void moveWindow(String sessionId, int oldIndex, int newIndex)
	{
		final session = _session(sessionId);
		final windows = session == null ? null : _moved(session.windows, oldIndex, newIndex);
		if (session != null && windows != null) state = state.withSession(session.copyWith(windows: windows));
	}

	/// Copia di [items] con l'elemento [oldIndex] spostato; null se non cambia niente.
	/// [newIndex] è la posizione prima dello spostamento (convenzione di Flutter).
	static List<T>? _moved<T>(List<T> items, int oldIndex, int newIndex)
	{
		if (oldIndex < 0 || oldIndex >= items.length) return null;
		final target = newIndex.clamp(0, items.length - 1);
		if (target == oldIndex) return null;
		final list = [...items];
		list.insert(target, list.removeAt(oldIndex));
		return list;
	}

	/// Chiude una finestra e le sue shell. L'ultima finestra chiude la sessione.
	void closeWindow(String sessionId, String windowId)
	{
		final session = _session(sessionId);
		final window = session?.windows.where((w) => w.id == windowId).firstOrNull;
		if (session == null || window == null) return;

		if (session.windows.length == 1)
		{
			deleteSession(sessionId);
			return;
		}

		for (final paneId in window.paneIds) _terminals.remove(paneId)?.dispose();
		final index = session.windows.indexOf(window);
		final windows = [...session.windows]..removeAt(index);
		final activeId = session.activeWindowId == windowId ? windows[(index - 1).clamp(0, windows.length - 1)].id : session.activeWindowId;
		state = state.withSession(session.copyWith(windows: windows, activeWindowId: activeId));
		_requestFocus(state.activePaneId);
	}

	/// Passa alla finestra successiva ([delta] = 1) o precedente (-1).
	void cycleWindow(int delta)
	{
		final session = state.current;
		if (session == null || session.windows.length < 2) return;
		final index = session.windows.indexWhere((w) => w.id == session.activeWindowId);
		final next = session.windows[(index + delta) % session.windows.length];
		selectWindow(session.id, next.id);
	}

	void selectWindowAt(int index)
	{
		final session = state.current;
		if (session == null || index < 0 || index >= session.windows.length) return;
		selectWindow(session.id, session.windows[index].id);
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- PANES ---------- //
	// --------------------------- //
	// --------------------------- //

	/// Divide il pannello attivo (o [paneId]) e apre un nuovo terminale accanto.
	/// Restituisce l'id del nuovo pannello.
	String? split(Axis axis, {ShellInfo? shell, String? paneId})
	{
		final session = state.current;
		final window = state.currentWindow;
		if (session == null || window == null) return null;

		final targetId = paneId ?? window.activePaneId;
		final target = PaneTree.findLeaf(window.root, targetId);
		if (target == null) return null;

		final leaf = PaneLeaf(
			Utils.newId('pane'),
			shellId: shell?.id ?? '',
			cwd: _terminals[targetId]?.folder ?? target.cwd ?? _defaultCwd(),
		);
		final splitNode = PaneSplit(Utils.newId('split'), axis: axis, first: target, second: leaf);
		final updated = window.copyWith(root: PaneTree.replace(window.root, targetId, splitNode), activePaneId: leaf.id);
		state = state.withSession(session.withWindow(updated));
		_ensureTerminals(leaf);
		_requestFocus(leaf.id);
		return leaf.id;
	}

	/// Nuovo pannello sul lato più lungo di quello attivo.
	String? splitAuto({ShellInfo? shell}) => split(_autoAxis(), shell: shell);

	/// Chiude un pannello e termina la sua shell. L'ultimo pannello chiude la finestra.
	void closePane(String paneId)
	{
		final found = _locatePane(paneId);
		if (found == null) return;
		final (session, window) = found;

		if (window.root is PaneLeaf)
		{
			closeWindow(session.id, window.id);
			return;
		}

		final sibling = PaneTree.siblingOf(window.root, paneId);
		final root = PaneTree.remove(window.root, paneId)!;
		final activeId = window.activePaneId == paneId && sibling != null ? PaneTree.leaves(sibling).first : window.activePaneId;

		state = state.withSession(session.withWindow(window.copyWith(root: root, activePaneId: activeId)));
		_terminals.remove(paneId)?.dispose();
		_requestFocus(state.activePaneId);
	}

	void closeActivePane()
	{
		final id = state.activePaneId;
		if (id != null) closePane(id);
	}

	void focusPane(String paneId)
	{
		final found = _locatePane(paneId);
		if (found == null) return;
		final (session, window) = found;
		if (window.activePaneId != paneId || session.activeWindowId != window.id || state.currentId != session.id)
		{
			state = state.withSession(session.withWindow(window.copyWith(activePaneId: paneId)).copyWith(activeWindowId: window.id)).copyWith(currentId: () => session.id);
		}
		_requestFocus(paneId);
	}

	void focusDirection(AxisDirection direction)
	{
		final window = state.currentWindow;
		if (window == null) return;
		final target = PaneTree.neighbor(window.root, window.activePaneId, direction);
		if (target != null) focusPane(target);
	}

	void setRatio(String splitId, double ratio)
	{
		final session = state.current;
		final window = state.currentWindow;
		if (session == null || window == null) return;
		final root = PaneTree.setRatio(window.root, splitId, ratio.clamp(minRatio, 1 - minRatio));
		state = state.withSession(session.withWindow(window.copyWith(root: root)));
	}

	/// Riavvia il pannello con un'altra shell (nella stessa cartella).
	void changePaneShell(String paneId, ShellInfo shell)
	{
		final found = _locatePane(paneId);
		if (found == null) return;
		final (session, window) = found;
		final old = PaneTree.findLeaf(window.root, paneId);
		if (old == null) return;

		final leaf = PaneLeaf(Utils.newId('pane'), shellId: shell.id, cwd: _terminals[paneId]?.folder ?? old.cwd);
		final activeId = window.activePaneId == paneId ? leaf.id : window.activePaneId;
		_terminals.remove(paneId)?.dispose();
		state = state.withSession(session.withWindow(window.copyWith(root: PaneTree.replace(window.root, paneId, leaf), activePaneId: activeId)));
		_ensureTerminals(leaf);
		_requestFocus(leaf.id);
	}

	void setViewport(Size size)
	{
		if (size.width > 0 && size.height > 0) _viewport = size;
	}

	/// Riporta il focus da tastiera sul pannello attivo (es. dopo aver chiuso un popup).
	void refocus() => _requestFocus(state.activePaneId);

	// ------------------------------ //
	// ------------------------------ //
	// ---------- COMMANDS ---------- //
	// ------------------------------ //
	// ------------------------------ //

	/// Esegue un comando salvato ([lines] = una riga per comando).
	void runCommand(List<String> lines, {required RunTarget target, ShellInfo? shell, String? name})
	{
		if (lines.isEmpty) return;
		switch (target)
		{
			case RunTarget.activePane:
				final id = state.activePaneId;
				final terminal = id == null ? null : _terminals[id];
				if (terminal == null)
				{
					_runIn(splitAuto(shell: shell), lines);
					return;
				}
				_runIn(id, lines);
				_requestFocus(id);
			case RunTarget.newPane:
				_runIn(splitAuto(shell: shell), lines);
			case RunTarget.newWindow:
				_runIn(newWindow(shell: shell, name: name), lines);
		}
	}

	/// Scrive [text] nel pannello attivo senza eseguirlo.
	void insertInActivePane(String text)
	{
		final id = state.activePaneId;
		if (id == null) return;
		_terminals[id]?.insert(text);
		_requestFocus(id);
	}

	/// Inserisce nel prompt (senza eseguirlo) il comando suggerito dopo la riapertura.
	void recallLastCommand([String? paneId])
	{
		final id = paneId ?? state.activePaneId;
		final terminal = id == null ? null : _terminals[id];
		final command = terminal?.recallHint.value;
		if (terminal == null || command == null) return;
		terminal.insert(command);
		_requestFocus(id);
	}

	/// Cancella gli ultimi comandi di tutti i pannelli (impostazione spenta).
	void clearLastCommands()
	{
		for (final t in _terminals.values)
		{
			t.lastCommand = null;
			t.recallHint.value = null;
		}
		PaneLeaf clear(PaneLeaf leaf) => leaf.copyWith(lastCommand: () => null);
		state = state.copyWith(sessions: [
			for (final s in state.sessions)
				s.copyWith(windows: [for (final w in s.windows) w.copyWith(root: PaneTree.mapLeaves(w.root, clear))]),
		]);
		saveNow();
	}

	// ------------------------------ //
	// ------------------------------ //
	// ---------- KEYBOARD ---------- //
	// ------------------------------ //
	// ------------------------------ //

	/// Scorciatoie da tastiera. [KeyEventResult.handled] = il tasto non va alla shell.
	///
	/// - Prefisso Ctrl+B, poi: `%` dividi a destra, `"` dividi sotto, `c` nuova finestra,
	///   `d` nascondi (detach), `x` chiudi pannello, `n`/`p` finestra successiva/precedente,
	///   `1`-`9` finestra N, frecce: cambia pannello, Ctrl+B: invia Ctrl+B alla shell.
	/// - Ctrl+K: inserisci comando salvato. F11 (o prefisso + `f`): modalità Focus.
	///   Prefisso + `w`: navigazione veloce tra sessioni e finestre, con anteprima.
	///   Prefisso + `r`: inserisci il comando suggerito dopo la riapertura.
	/// - Ctrl+Shift+E / O / W: dividi a destra / sotto / chiudi pannello.
	/// - Alt+frecce: cambia pannello.
	/// - Invio: non viene intercettato, ma prima si legge il comando dallo schermo
	///   (per ricordarlo come ultimo comando del pannello [paneId]).
	KeyEventResult handleKey(KeyEvent event, {String? paneId})
	{
		if (event is KeyRepeatEvent && event.logicalKey == _heldKey) return KeyEventResult.handled;
		if (event is KeyDownEvent || event.logicalKey == _heldKey) _heldKey = null;
		if (event is KeyUpEvent) return KeyEventResult.ignored;

		final keyboard = HardwareKeyboard.instance;
		final ctrl = keyboard.isControlPressed;
		final shift = keyboard.isShiftPressed;
		final alt = keyboard.isAltPressed;
		final key = event.logicalKey;

		if (_prefixActive) return _handlePrefixed(event, ctrl);

		final isEnter = key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter;
		if (isEnter && event is KeyDownEvent && !ctrl && !shift && !alt) _captureCommand(paneId ?? state.activePaneId);

		if (ctrl && !shift && !alt && key == LogicalKeyboardKey.keyB)
		{
			_setPrefix(true);
			return KeyEventResult.handled;
		}

		VoidCallback? action;
		if (ctrl && !shift && !alt && key == LogicalKeyboardKey.keyK) action = () => ref.read(commandPaletteProvider.notifier).toggle();
		if (!ctrl && !shift && !alt && key == LogicalKeyboardKey.f11) action = () => ref.read(focusModeProvider.notifier).toggle();
		if (ctrl && shift && !alt)
		{
			if (key == LogicalKeyboardKey.keyE) action = () => split(Axis.horizontal);
			if (key == LogicalKeyboardKey.keyO) action = () => split(Axis.vertical);
			if (key == LogicalKeyboardKey.keyW) action = closeActivePane;
		}
		if (alt && !ctrl && !shift)
		{
			final direction = _arrowDirection(key);
			if (direction != null) action = () => focusDirection(direction);
		}

		if (action == null) return KeyEventResult.ignored;
		if (event is KeyDownEvent) action();
		return KeyEventResult.handled;
	}

	KeyEventResult _handlePrefixed(KeyEvent event, bool ctrl)
	{
		final key = event.logicalKey;
		// Shift, Ctrl, Alt da soli: si aspetta il tasto vero.
		if (_isModifier(key)) return KeyEventResult.ignored;
		if (event is! KeyDownEvent) return KeyEventResult.handled;
		_setPrefix(false);
		_heldKey = key;

		if (ctrl && key == LogicalKeyboardKey.keyB)
		{
			final id = state.activePaneId;
			if (id != null) _terminals[id]?.write('\x02');
			return KeyEventResult.handled;
		}

		final direction = _arrowDirection(key);
		if (direction != null)
		{
			focusDirection(direction);
			return KeyEventResult.handled;
		}

		final char = event.character ?? '';
		switch (char)
		{
			case '%':
				split(Axis.horizontal);
			case '"':
				split(Axis.vertical);
			case 'c':
				newWindow();
			case 'f':
				ref.read(focusModeProvider.notifier).toggle();
			case 'w':
				ref.read(windowSwitcherProvider.notifier).toggle();
			case 'r':
				recallLastCommand();
			case 'd':
				AppWindow.hide();
			case 'x':
				closeActivePane();
			case 'n':
				cycleWindow(1);
			case 'p':
				cycleWindow(-1);
			default:
				final digit = int.tryParse(char);
				if (digit != null && digit > 0) selectWindowAt(digit - 1);
		}
		return KeyEventResult.handled;
	}

	// --------------------------------- //
	// --------------------------------- //
	// ---------- PERSISTENCE ---------- //
	// --------------------------------- //
	// --------------------------------- //

	/// Salva subito (es. prima di uscire).
	Future<void> saveNow()
	{
		_saveTimer?.cancel();
		return ref.read(storageServiceProvider).writeJson(fileName, _snapshot().toJson());
	}

	void _scheduleSave()
	{
		_saveTimer?.cancel();
		_saveTimer = Timer(const Duration(milliseconds: 500), saveNow);
	}

	/// Stato da salvare: ogni pannello ricorda la sua cartella corrente e il suo ultimo comando.
	SessionsState _snapshot()
	{
		final remember = ref.read(settingsProvider).rememberLastCommand;

		PaneLeaf withLiveData(PaneLeaf leaf)
		{
			final terminal = _terminals[leaf.id];
			final cwd = terminal?.folder ?? leaf.cwd;
			final lastCommand = remember ? (terminal?.lastCommand ?? leaf.lastCommand) : null;
			return leaf.copyWith(cwd: () => cwd, lastCommand: () => lastCommand);
		}

		return state.copyWith(sessions: [
			for (final s in state.sessions)
				s.copyWith(windows: [for (final w in s.windows) w.copyWith(root: PaneTree.mapLeaves(w.root, withLiveData))]),
		]);
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	TermSession? _session(String id) => state.sessions.where((s) => s.id == id).firstOrNull;

	(TermSession, TermWindow)? _locatePane(String paneId)
	{
		for (final session in state.sessions)
		{
			for (final window in session.windows)
			{
				if (PaneTree.findLeaf(window.root, paneId) != null) return (session, window);
			}
		}
		return null;
	}

	/// Avvia le shell di tutti i pannelli della sessione [id].
	SessionsState _start(SessionsState current, String id)
	{
		final session = current.sessions.where((s) => s.id == id).firstOrNull;
		if (session == null) return current;
		for (final window in session.windows) _ensureTerminals(window.root);
		return current.copyWith(running: {...current.running, id});
	}

	void _ensureTerminals(PaneNode node)
	{
		for (final id in PaneTree.leaves(node))
		{
			if (_terminals.containsKey(id)) continue;
			final leaf = PaneTree.findLeaf(node, id)!;
			final shell = shellOf(leaf);
			if (shell == null) continue;

			final terminal = TerminalSession(id: id, shell: shell, workingDirectory: _existingFolder(leaf.cwd) ?? _defaultCwd());
			final settings = ref.read(settingsProvider);
			terminal.copyOnSelect = settings.copyOnSelect;
			// Pannello ripristinato: il suo ultimo comando viene suggerito nell'intestazione.
			if (settings.rememberLastCommand && leaf.lastCommand != null)
			{
				terminal.lastCommand = leaf.lastCommand;
				terminal.recallHint.value = leaf.lastCommand;
			}
			// Shell chiusa con `exit` (codice 0): chiudi il pannello. Con errore resta aperto per leggere il messaggio.
			terminal.onExit = (code)
			{
				if (code == 0) closePane(id);
			};
			// Si salva a ogni cambio di cartella: resta anche se l'app viene chiusa di colpo.
			terminal.onFolderChanged = _scheduleSave;
			terminal.start();
			_terminals[id] = terminal;
		}
	}

	/// Esegue [lines] nel pannello [paneId] e le ricorda come suo ultimo comando.
	void _runIn(String? paneId, List<String> lines)
	{
		final terminal = paneId == null ? null : _terminals[paneId];
		if (terminal == null) return;
		terminal.runWhenReady(lines);
		_record(terminal, lines.join('\n'));
	}

	/// Invio premuto: se la riga è un prompt della shell, il comando diventa l'ultimo del pannello.
	void _captureCommand(String? paneId)
	{
		final terminal = paneId == null ? null : _terminals[paneId];
		final command = terminal?.readPromptCommand();
		if (terminal == null || command == null) return;
		_record(terminal, command);
	}

	void _record(TerminalSession terminal, String command)
	{
		// Il suggerimento sparisce comunque: è stato eseguito un nuovo comando.
		terminal.recallHint.value = null;
		if (!ref.read(settingsProvider).rememberLastCommand) return;
		terminal.recordCommand(command);
		_scheduleSave();
	}

	String? _defaultCwd()
	{
		final folder = ref.read(settingsProvider).startFolder.trim();
		if (folder.isNotEmpty && Directory(folder).existsSync()) return folder;
		return Utils.homeDirectory;
	}

	/// Cartella salvata di un pannello, o null se non esiste più.
	/// Le versioni precedenti potevano salvarla in stile Git Bash (`/c/...`, `~/...`).
	static String? _existingFolder(String? path)
	{
		final folder = path == null ? null : PromptParser.toLocalPath(path, home: Utils.homeDirectory);
		return folder != null && Directory(folder).existsSync() ? folder : null;
	}

	static String _uniqueName(String base, Iterable<String> taken)
	{
		final used = taken.toSet();
		for (var i = 1; ; i++)
		{
			final name = '$base-$i';
			if (!used.contains(name)) return name;
		}
	}

	/// Divide a destra se il pannello attivo è più largo che alto, altrimenti sotto.
	Axis _autoAxis()
	{
		final window = state.currentWindow;
		if (window == null) return Axis.horizontal;
		final rect = PaneTree.layout(window.root)[window.activePaneId];
		if (rect == null) return Axis.horizontal;
		final width = rect.width * _viewport.width;
		final height = rect.height * _viewport.height;
		// I caratteri sono più alti che larghi: si preferisce dividere in larghezza.
		return width >= height * 1.2 ? Axis.horizontal : Axis.vertical;
	}

	void _setPrefix(bool active)
	{
		_prefixTimer?.cancel();
		_prefixActive = active;
		if (active) _prefixTimer = Timer(_prefixTimeout, () => _prefixActive = false);
	}

	static AxisDirection? _arrowDirection(LogicalKeyboardKey key)
	{
		return switch (key)
		{
			LogicalKeyboardKey.arrowLeft => AxisDirection.left,
			LogicalKeyboardKey.arrowRight => AxisDirection.right,
			LogicalKeyboardKey.arrowUp => AxisDirection.up,
			LogicalKeyboardKey.arrowDown => AxisDirection.down,
			_ => null,
		};
	}

	static bool _isModifier(LogicalKeyboardKey key)
	{
		return key == LogicalKeyboardKey.shiftLeft || key == LogicalKeyboardKey.shiftRight ||
			key == LogicalKeyboardKey.controlLeft || key == LogicalKeyboardKey.controlRight ||
			key == LogicalKeyboardKey.altLeft || key == LogicalKeyboardKey.altRight ||
			key == LogicalKeyboardKey.metaLeft || key == LogicalKeyboardKey.metaRight;
	}

	/// Dà il focus da tastiera al terminale: subito se è già sullo schermo, così il primo carattere
	/// non va perso o nel pannello di prima. Si ripete dopo il frame perché il widget può essere
	/// nuovo o cambiare posto nell'albero (es. dopo una divisione).
	/// Un prefisso in attesa si annulla: il prossimo tasto è per il terminale.
	void _requestFocus(String? id)
	{
		if (id == null) return;
		_setPrefix(false);

		void focus() => _terminals[id]?.focusNode.requestFocus();
		if (_terminals[id]?.focusNode.context?.mounted ?? false) focus();
		SchedulerBinding.instance.addPostFrameCallback((_) => focus());
		SchedulerBinding.instance.ensureVisualUpdate();
	}
}
