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
		return text.endsWith('>') || text.endsWith(r'$') || text.endsWith('#') || text.endsWith('%');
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

	/// Prompt seguiti dal comando digitato (per leggere il comando quando si preme Invio).
	static final _commandPatterns = [
		RegExp(r'^PS (?:[A-Za-z]:\\[^>]*|\\\\[^>]+)> ?(.*)$'),
		RegExp(r'^[A-Za-z]:\\[^>]*>(.*)$'),
		RegExp(r'^\S+@[^:\s]+:\S*?[$#%] (.*)$'),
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
