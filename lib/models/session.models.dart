import 'package:splitshell/services/pane_tree.services.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/models/pane.models.dart';

/// Finestra di una sessione (una scheda in alto): un albero di pannelli.
class TermWindow
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	final String id;
	final String name;
	final PaneNode root;
	final String activePaneId;

	const TermWindow({required this.id, required this.name, required this.root, required this.activePaneId});

	/// Finestra nuova con un solo pannello.
	factory TermWindow.single(String name, {String shellId = '', String? cwd})
	{
		final leaf = PaneLeaf(Utils.newId('pane'), shellId: shellId, cwd: cwd);
		return TermWindow(id: Utils.newId('win'), name: name, root: leaf, activePaneId: leaf.id);
	}

	List<String> get paneIds => PaneTree.leaves(root);

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	TermWindow copyWith({String? name, PaneNode? root, String? activePaneId})
	{
		return TermWindow(
			id: id,
			name: name ?? this.name,
			root: root ?? this.root,
			activePaneId: activePaneId ?? this.activePaneId,
		);
	}

	Map<String, dynamic> toJson() => {'id': id, 'name': name, 'root': PaneTree.toJson(root), 'activePaneId': activePaneId};

	static TermWindow? fromJson(Object? json)
	{
		if (json is! Map) return null;
		final root = PaneTree.fromJson(json['root']);
		if (root == null) return null;

		final leaves = PaneTree.leaves(root);
		final active = json['activePaneId'];
		return TermWindow(
			id: json['id'] is String ? json['id'] as String : Utils.newId('win'),
			name: json['name'] is String ? json['name'] as String : 'main',
			root: root,
			activePaneId: active is String && leaves.contains(active) ? active : leaves.first,
		);
	}
}

/// Sessione: un gruppo di finestre (come una sessione di tmux).
class TermSession
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	final String id;
	final String name;
	final List<TermWindow> windows;
	final String activeWindowId;

	const TermSession({required this.id, required this.name, required this.windows, required this.activeWindowId});

	/// Sessione nuova con una finestra e un pannello.
	factory TermSession.create(String name, {String shellId = '', String? cwd})
	{
		final window = TermWindow.single('main', shellId: shellId, cwd: cwd);
		return TermSession(id: Utils.newId('session'), name: name, windows: [window], activeWindowId: window.id);
	}

	TermWindow get activeWindow => windows.firstWhere((w) => w.id == activeWindowId, orElse: () => windows.first);

	List<String> get paneIds => [for (final w in windows) ...w.paneIds];

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	TermSession copyWith({String? name, List<TermWindow>? windows, String? activeWindowId})
	{
		return TermSession(
			id: id,
			name: name ?? this.name,
			windows: windows ?? this.windows,
			activeWindowId: activeWindowId ?? this.activeWindowId,
		);
	}

	/// Sostituisce la finestra con lo stesso id.
	TermSession withWindow(TermWindow window) => copyWith(windows: [for (final w in windows) w.id == window.id ? window : w]);

	Map<String, dynamic> toJson() => {
		'id': id,
		'name': name,
		'activeWindowId': activeWindowId,
		'windows': [for (final w in windows) w.toJson()],
	};

	static TermSession? fromJson(Object? json)
	{
		if (json is! Map || json['windows'] is! List) return null;
		final windows = (json['windows'] as List).map(TermWindow.fromJson).whereType<TermWindow>().toList();
		if (windows.isEmpty) return null;

		final active = json['activeWindowId'];
		return TermSession(
			id: json['id'] is String ? json['id'] as String : Utils.newId('session'),
			name: json['name'] is String ? json['name'] as String : 'session',
			windows: windows,
			activeWindowId: active is String && windows.any((w) => w.id == active) ? active : windows.first.id,
		);
	}
}

/// Stato della sezione Sessioni.
/// [running] = sessioni con le shell avviate (le altre sono "stopped").
class SessionsState
{
	final List<TermSession> sessions;
	final String? currentId;
	final Set<String> running;

	const SessionsState({this.sessions = const [], this.currentId, this.running = const {}});

	TermSession? get current => sessions.where((s) => s.id == currentId).firstOrNull;

	TermWindow? get currentWindow => current?.activeWindow;

	String? get activePaneId => currentWindow?.activePaneId;

	SessionsState copyWith({List<TermSession>? sessions, String? Function()? currentId, Set<String>? running})
	{
		return SessionsState(
			sessions: sessions ?? this.sessions,
			currentId: currentId == null ? this.currentId : currentId(),
			running: running ?? this.running,
		);
	}

	/// Sostituisce la sessione con lo stesso id.
	SessionsState withSession(TermSession session) => copyWith(sessions: [for (final s in sessions) s.id == session.id ? session : s]);

	Map<String, dynamic> toJson() => {
		'version': 1,
		'currentId': currentId,
		'sessions': [for (final s in sessions) s.toJson()],
	};

	static SessionsState fromJson(Object? json)
	{
		if (json is! Map || json['sessions'] is! List) return const SessionsState();
		final sessions = (json['sessions'] as List).map(TermSession.fromJson).whereType<TermSession>().toList();
		final current = json['currentId'];
		return SessionsState(
			sessions: sessions,
			currentId: current is String && sessions.any((s) => s.id == current) ? current : sessions.firstOrNull?.id,
		);
	}
}
