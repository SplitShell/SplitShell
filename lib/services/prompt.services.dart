import 'package:splitshell/services/utils.services.dart';

/// Riconoscimento del prompt delle shell: serve a capire quando la shell è pronta
/// e qual è la cartella corrente.
class PromptParser
{
	PromptParser._();

	/// PowerShell: `PS C:\cartella>`
	static final _powershell = RegExp(r'^PS ([A-Za-z]:\\[^>]*|\\\\[^>]+)>\s*$');

	/// cmd: `C:\cartella>`
	static final _cmd = RegExp(r'^([A-Za-z]:\\[^>]*)>\s*$');

	/// Git Bash (riga sopra il `$`): `utente@pc MINGW64 ~/cartella (branch)`
	/// Il percorso può contenere spazi; il branch finale tra parentesi viene escluso.
	static final _gitBash = RegExp(r'^\S+@\S+ (?:MINGW|MSYS|UCRT|CLANG)\w* (.+?)(?: \([^)]*\))?\s*$');

	/// bash/zsh classico: `utente@pc:~/cartella$`
	static final _unix = RegExp(r'^\S+@[^:\s]+:(\S+?)[$#%]\s*$');

	/// La riga finisce come un prompt.
	static bool looksLikePrompt(String line)
	{
		final text = line.trimRight();
		return text.endsWith('>') || text.endsWith(r'$') || text.endsWith('#') || text.endsWith('%') || text.endsWith('❯');
	}

	/// Cartella corrente dal prompt, o null se non riconosciuta.
	/// [line] è la riga del cursore, [previous] quella sopra (Git Bash usa due righe).
	static String? cwdFromPrompt(String line, String previous)
	{
		final text = line.trimRight();
		final ps = _powershell.firstMatch(text);
		if (ps != null) return ps.group(1);

		final cmd = _cmd.firstMatch(text);
		if (cmd != null) return cmd.group(1);

		final unix = _unix.firstMatch(text);
		if (unix != null) return unix.group(1);

		if (text == r'$' || text == '#')
		{
			final bash = _gitBash.firstMatch(previous.trimRight());
			if (bash != null) return bash.group(1);
		}
		return null;
	}

	/// Titolo impostato da Git Bash a ogni prompt: `MINGW64:/c/cartella` (percorso sempre completo).
	static final _gitBashTitle = RegExp(r'^(?:MINGW|MSYS|UCRT|CLANG)\w*:(/.*)$');

	/// Percorso di un disco in stile Git Bash (`/c/cartella`) o WSL (`/mnt/c/cartella`).
	static final _drivePath = RegExp(r'^(?:/mnt)?/([A-Za-z])(/.*)?$');

	static final _windowsPath = RegExp(r'^[A-Za-z]:\\');

	/// Cartella corrente dal titolo di Git Bash, o null se il titolo è di un altro programma.
	static String? cwdFromTitle(String title)
	{
		final path = _gitBashTitle.firstMatch(title)?.group(1);
		return path == null ? null : toLocalPath(path, temp: Utils.env('TEMP'));
	}

	/// Converte la cartella scritta da una shell in un percorso usabile dal sistema
	/// (es. `/c/progetti` -> `C:\progetti`), o null se non è possibile (es. cartelle interne di WSL).
	/// [home] sostituisce `~`: null se `~` non è la home di questo computer.
	/// [temp] sostituisce `/tmp`: Git Bash chiama così la cartella temporanea di Windows.
	/// [windows] si può cambiare nei test.
	static String? toLocalPath(String path, {String? home, String? temp, bool? windows})
	{
		final onWindows = windows ?? Utils.isWindows;
		if (path == '~' || path.startsWith('~/'))
		{
			if (home == null) return null;
			final rest = path.substring(1);
			return home + (onWindows ? rest.replaceAll('/', r'\') : rest);
		}
		if (!onWindows) return path.startsWith('/') ? path : null;
		if (_windowsPath.hasMatch(path)) return path;

		if (temp != null && (path == '/tmp' || path.startsWith('/tmp/'))) return temp + path.substring(4).replaceAll('/', r'\');

		final drive = _drivePath.firstMatch(path);
		if (drive == null) return null;
		return '${drive.group(1)!.toUpperCase()}:${(drive.group(2) ?? '/').replaceAll('/', r'\')}';
	}

	/// Prompt seguiti dal comando digitato (per leggere il comando quando si preme Invio).
	static final _commandPatterns = [
		RegExp(r'^PS (?:[A-Za-z]:\\[^>]*|\\\\[^>]+)> ?(.*)$'),
		RegExp(r'^[A-Za-z]:\\[^>]*>(.*)$'),
		// Anche con un ambiente virtuale davanti: `(venv) utente@pc:~$ `.
		RegExp(r'^(?:\(\S+\) )?\S+@[^:\s]+:\S*?[$#%] (.*)$'),
		// Fedora, Arch: `[utente@pc cartella]$ `
		RegExp(r'^(?:\(\S+\) )?\[\S+@\S+ [^\]]+\][$#] (.*)$'),
		// zsh: `utente@pc cartella % ` o `pc% `
		RegExp(r'^\S+@\S+ \S+ [%#] (.*)$'),
		RegExp(r'^[A-Za-z][\w.-]*[%#] (.*)$'),
		// fish: `utente@pc ~/cartella (branch)> `
		RegExp(r'^\S+@\S+ [~/][^>]*> (.*)$'),
		// Starship, Pure, Oh My Posh.
		RegExp(r'^[❯➜λ] (?! )(.*)$'),
		// Git Bash: il prompt è su due righe, la seconda inizia con "$ ".
		RegExp(r'^[$#] (.*)$'),
	];

	/// Comando scritto dopo il prompt, o null se la riga non è un prompt della shell
	/// (es. dentro un altro programma) o il comando è vuoto.
	static String? commandFromPrompt(String line)
	{
		for (final pattern in _commandPatterns)
		{
			final match = pattern.firstMatch(line);
			if (match == null) continue;
			final command = match.group(1)!.trim();
			return command.isEmpty ? null : command;
		}
		return null;
	}
}
