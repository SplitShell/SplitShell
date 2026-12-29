import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:xterm/xterm.dart';

import 'package:splitshell/services/mouse.services.dart';
import 'package:splitshell/services/powershell.services.dart';
import 'package:splitshell/services/process.services.dart';
import 'package:splitshell/services/prompt.services.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/models/shell.models.dart';

/// Sessione di terminale di un pannello: shell (pty) + buffer del terminale.
/// Vive fuori dai widget, così sopravvive quando i pannelli si spostano nell'albero.
class TerminalSession
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	final String id;
	final ShellInfo shell;
	final String? workingDirectory;

	final wheel = WheelMouseHandler();
	late final Terminal terminal = _PaneTerminal(maxLines: 10000, mouseHandler: wheel);

	/// I programmi che leggono il mouse ricevono anche movimenti e trascinamenti (con Shift si seleziona).
	final controller = TerminalController(pointerInputs: const PointerInputs.all());
	final focusNode = FocusNode();

	/// Cartella corrente come la scrive la shell (es. `~/progetti`), solo da mostrare.
	late final cwd = ValueNotifier<String?>(workingDirectory);

	/// Cartella corrente come percorso del sistema: si può salvare e riusare per avviare una shell.
	late String? folder = workingDirectory;

	/// Chiamato quando [folder] cambia (es. dopo un `cd`).
	VoidCallback? onFolderChanged;

	/// Git Bash comunica la cartella nel titolo: è più affidabile del suo prompt.
	bool _folderFromTitle = false;

	/// Ultimo comando eseguito nel pannello (letto all'Invio o da "Run").
	String? lastCommand;

	/// Comando suggerito nell'intestazione dopo la riapertura ("↺ ..."). Null = nessun suggerimento.
	/// Sparisce appena si esegue un nuovo comando nel pannello.
	final recallHint = ValueNotifier<String?>(null);

	/// Chiamato quando la shell termina da sola (es. comando `exit`).
	void Function(int exitCode)? onExit;

	/// Copia automatica del testo selezionato negli appunti.
	bool copyOnSelect = false;

	Pty? _pty;
	StreamSubscription<String>? _output;
	Timer? _copyTimer;
	Timer? _resizeTimer;
	Timer? _promptTimer;
	String? _lastCopied;
	bool _disposed = false;

	/// Ritardo prima di passare la nuova dimensione alla shell: durante un trascinamento
	/// la shell riceve solo la dimensione finale (ogni resize le fa ridisegnare il prompt).
	static const _resizeDelay = Duration(milliseconds: 60);

	/// La cartella si legge dal prompt solo quando l'output si ferma.
	static const _promptDelay = Duration(milliseconds: 120);

	/// Per capire quando la shell è pronta: primo output ricevuto e ultimo output.
	final _firstOutput = Completer<void>();
	DateTime _lastOutput = DateTime.now();

	TerminalSession({required this.id, required this.shell, this.workingDirectory})
	{
		controller.addListener(_onSelectionChanged);
		terminal.onTitleChange = _onTitle;
	}

	/// PID della shell, o null se non avviata.
	int? get pid => _pty?.pid;

	bool get isRunning => _pty != null && !_disposed;

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	void start()
	{
		if (_pty != null || _disposed) return;

		final dir = workingDirectory;
		final Pty pty;
		try
		{
			pty = Pty.start(
				shell.executable,
				arguments: [...shell.arguments, if (shell.id == 'powershell' && !shell.isCustom) ...PowerShellService.fullTablesArguments],
				workingDirectory: dir != null && Directory(dir).existsSync() ? dir : null,
				// flutter_pty copia solo poche variabili: senza tutto l'ambiente PowerShell non parte.
				// Il tipo di terminale però è il nostro, non quello da cui è partita l'app.
				environment: {...Platform.environment, if (!Utils.isWindows) ...{'TERM': 'xterm-256color', 'COLORTERM': 'truecolor'}},
				columns: terminal.viewWidth,
				rows: terminal.viewHeight,
			);
		}
		catch (e)
		{
			terminal.write('Could not start ${shell.name}: $e\r\n');
			return;
		}
		_pty = pty;

		_output = pty.output
			.cast<List<int>>()
			.transform(const Utf8Decoder(allowMalformed: true))
			.listen(_onOutput);

		pty.exitCode.then((code)
		{
			if (_disposed) return;
			terminal.write('\r\n[process exited with code $code]\r\n');
			onExit?.call(code);
		});

		terminal.onOutput = (data) => pty.write(const Utf8Encoder().convert(data));
		terminal.onResize = (width, height, pixelWidth, pixelHeight)
		{
			_resizeTimer?.cancel();
			_resizeTimer = Timer(_resizeDelay, ()
			{
				if (!_disposed) pty.resize(height, width);
			});
		};
	}

	/// Invia testo alla shell come se fosse digitato.
	void write(String text)
	{
		if (_disposed) return;
		_pty?.write(const Utf8Encoder().convert(text));
	}

	/// Scrive [text] nel prompt senza premere Invio (es. Ctrl+K).
	/// Non passa da [Terminal.paste]: quello trasforma gli a capo in Invio.
	void insert(String text) => terminal.bracketedPasteMode ? terminal.paste(text) : terminal.textInput(text);

	/// Esegue [lines] (una riga = un comando) quando la shell è pronta, cioè quando:
	/// - non arriva output da almeno [idle]
	/// - la riga del cursore finisce come un prompt (`>`, `$`, `#`, `%`)
	/// Linux/macOS: i prompt personalizzati possono finire in altri modi, basta 1 secondo senza output.
	/// Dopo [timeout] invia comunque.
	Future<void> runWhenReady(List<String> lines, {Duration idle = const Duration(milliseconds: 300), Duration timeout = const Duration(seconds: 10)}) async
	{
		if (lines.isEmpty) return;
		final deadline = DateTime.now().add(timeout);

		await _firstOutput.future.timeout(timeout, onTimeout: () {});
		while (DateTime.now().isBefore(deadline) && !_disposed)
		{
			final quiet = DateTime.now().difference(_lastOutput);
			if (quiet >= idle && PromptParser.looksLikePrompt(_cursorLine())) break;
			if (!Utils.isWindows && quiet >= const Duration(seconds: 1)) break;
			await Future<void>.delayed(quiet >= idle ? const Duration(milliseconds: 100) : idle - quiet);
		}

		// \r = tasto Invio.
		write('${lines.join('\r')}\r');
	}

	/// Comando che sta per essere eseguito con Invio, letto dallo schermo:
	/// la riga del prompt (anche se va a capo) fino al cursore, senza il prompt.
	/// Null se la riga non è un prompt della shell (es. dentro un altro programma).
	/// Si legge solo fino al cursore per non includere i suggerimenti grigi di PowerShell 7.
	String? readPromptCommand()
	{
		final buffer = terminal.buffer;
		final y = buffer.absoluteCursorY;
		if (y < 0 || y >= buffer.lines.length) return null;

		final text = StringBuffer();
		var start = y;
		while (start > 0 && buffer.lines[start].isWrapped) start--;
		for (var i = start; i < y; i++) text.write(buffer.lines[i].getText());
		text.write(buffer.lines[y].getText(0, buffer.cursorX));

		return PromptParser.commandFromPrompt(text.toString());
	}

	/// Registra un comando eseguito: diventa l'ultimo comando e toglie il suggerimento.
	void recordCommand(String command)
	{
		lastCommand = command;
		recallHint.value = null;
	}

	/// Termina subito la shell. Controller e focus vengono liberati dopo il frame,
	/// quando il widget del terminale è già stato rimosso.
	void dispose()
	{
		if (_disposed) return;
		_disposed = true;
		onExit = null;
		onFolderChanged = null;
		_copyTimer?.cancel();
		_resizeTimer?.cancel();
		_promptTimer?.cancel();
		_output?.cancel();
		// Bash e zsh ignorano SIGTERM quando sono interattive: SIGHUP è il segnale di terminale chiuso.
		_pty?.kill(Utils.isWindows ? ProcessSignal.sigterm : ProcessSignal.sighup);

		SchedulerBinding.instance.addPostFrameCallback((_)
		{
			controller.removeListener(_onSelectionChanged);
			controller.dispose();
			focusNode.dispose();
			cwd.dispose();
			recallHint.dispose();
		});
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	void _onOutput(String data)
	{
		terminal.write(data);
		_lastOutput = DateTime.now();
		if (!_firstOutput.isCompleted) _firstOutput.complete();

		_promptTimer?.cancel();
		_promptTimer = Timer(_promptDelay, _readCwd);
	}

	void _readCwd()
	{
		if (_disposed) return;
		final line = _cursorLine();
		final dir = PromptParser.cwdFromPrompt(line, _previousLine());

		// Linux: la cartella vera la dice il sistema, qualunque sia il prompt.
		final shellPid = pid;
		final real = shellPid == null ? null : ProcessService.currentDirectory(shellPid);
		if (real != null)
		{
			cwd.value = dir ?? Utils.shortenHome(real);
			_setFolder(real);
			return;
		}

		if (dir == null) return;
		if (dir != cwd.value) cwd.value = dir;

		// Su Windows `~` è la home locale solo in Git Bash (prompt "$" da solo): in WSL o ssh è un'altra.
		final isGitBash = Utils.isWindows && (line == r'$' || line == '#');
		if (isGitBash && _folderFromTitle) return;
		_setFolder(PromptParser.toLocalPath(
			dir,
			home: isGitBash || !Utils.isWindows ? Utils.homeDirectory : null,
			temp: isGitBash ? Utils.env('TEMP') : null,
		));
	}

	void _onTitle(String title)
	{
		if (_disposed) return;
		final dir = PromptParser.cwdFromTitle(title);
		if (dir == null) return;
		_folderFromTitle = true;
		_setFolder(dir);
	}

	void _setFolder(String? dir)
	{
		if (dir == null || dir == folder || !Directory(dir).existsSync()) return;
		folder = dir;
		onFolderChanged?.call();
	}

	String _cursorLine() => _fullLine(terminal.buffer.absoluteCursorY);

	/// Riga sopra quella del cursore.
	String _previousLine() => _fullLine(_lineStart(terminal.buffer.absoluteCursorY) - 1);

	/// Testo fino alla riga [y], unendo i pezzi andati a capo (pannelli stretti).
	String _fullLine(int y)
	{
		final lines = terminal.buffer.lines;
		if (y < 0 || y >= lines.length) return '';
		return [for (var i = _lineStart(y); i <= y; i++) lines[i].getText()].join().trimRight();
	}

	/// Prima riga del testo andato a capo che contiene la riga [y].
	int _lineStart(int y)
	{
		final lines = terminal.buffer.lines;
		var start = y;
		while (start > 0 && start < lines.length && lines[start].isWrapped) start--;
		return start;
	}

	void _onSelectionChanged()
	{
		if (!copyOnSelect) return;
		_copyTimer?.cancel();
		final selection = controller.selection;
		if (selection == null) return;

		// Copia quando la selezione smette di cambiare (fine del trascinamento).
		_copyTimer = Timer(const Duration(milliseconds: 300), ()
		{
			final current = controller.selection;
			if (current == null || _disposed) return;
			final text = terminal.clipboardText(current);
			if (text.isEmpty || text == _lastCopied) return;
			_lastCopied = text;
			Clipboard.setData(ClipboardData(text: text));
		});
	}
}

/// Terminale la cui dimensione la decide solo il pannello.
/// Dopo ogni ridimensionamento ConPTY rimanda la dimensione alla shell (`CSI 8 ; righe ; colonne t`) e xterm
/// la applica: se arriva in ritardo, il terminale resta più grande o più piccolo del pannello, e la
/// rotellina scorre le righe in eccesso invece di arrivare al programma.
class _PaneTerminal extends Terminal
{
	_PaneTerminal({super.maxLines, super.mouseHandler});

	/// Il pannello passa sempre anche i pixel; la richiesta che arriva dalla shell non li ha.
	@override
	void resize(int newWidth, int newHeight, [int? pixelWidth, int? pixelHeight])
	{
		if (pixelWidth == null) return;
		super.resize(newWidth, newHeight, pixelWidth, pixelHeight);
	}
}
