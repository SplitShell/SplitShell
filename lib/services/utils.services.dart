import 'dart:io';

/// Utility generiche, senza stato.
class Utils
{
	Utils._();

	static bool get isWindows => Platform.isWindows;
	static bool get isLinux => Platform.isLinux;
	static bool get isMacOS => Platform.isMacOS;

	static int _idCounter = 0;

	/// Id univoco (tempo + contatore), es. `pane-lx3k2a0`.
	static String newId(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_idCounter++).toRadixString(36)}';

	/// Cartella home dell'utente.
	static String? get homeDirectory => env('USERPROFILE') ?? env('HOME');

	/// Percorso con `~` al posto della home (solo da mostrare). [home] si può cambiare nei test.
	static String shortenHome(String path, {String? home})
	{
		home ??= homeDirectory;
		if (home == null) return path;
		if (path == home) return '~';
		return path.startsWith('$home/') ? '~${path.substring(home.length)}' : path;
	}

	/// Variabile d'ambiente, o null se non presente/vuota.
	static String? env(String key)
	{
		final value = Platform.environment[key];
		if (value == null || value.isEmpty) return null;
		return value;
	}

	/// Unisce parti di un percorso con il separatore del sistema.
	static String joinPath(List<String> parts) => parts.join(Platform.pathSeparator);

	/// Cerca un eseguibile nel PATH. Restituisce il percorso completo o null.
	static String? findInPath(String name)
	{
		final path = env('PATH') ?? env('Path');
		if (path == null) return null;

		final separator = isWindows ? ';' : ':';
		for (final dir in path.split(separator))
		{
			if (dir.isEmpty) continue;
			final candidate = joinPath([dir, name]);
			if (File(candidate).existsSync()) return candidate;
		}
		return null;
	}

	/// Divide una riga di argomenti sugli spazi, rispettando le virgolette doppie.
	/// Es. `--login -c "echo ciao"` -> [`--login`, `-c`, `echo ciao`].
	static List<String> splitArgs(String text)
	{
		final args = <String>[];
		final current = StringBuffer();
		var inQuotes = false;
		var hasToken = false;

		for (final char in text.split(''))
		{
			if (char == '"')
			{
				inQuotes = !inQuotes;
				hasToken = true;
			}
			else if (char.trim().isEmpty && !inQuotes)
			{
				if (hasToken) args.add(current.toString());
				current.clear();
				hasToken = false;
			}
			else
			{
				current.write(char);
				hasToken = true;
			}
		}
		if (hasToken) args.add(current.toString());
		return args;
	}

	/// Opposto di [splitArgs]: argomenti con spazi tra virgolette.
	static String joinArgs(List<String> args) => args.map((a) => a.contains(' ') || a.isEmpty ? '"$a"' : a).join(' ');
}
