import 'package:splitshell/models/command.models.dart';

/// Segnaposto `{{nome}}` nei comandi: ricerca e sostituzione.
class CommandTemplate
{
	CommandTemplate._();

	/// `{{nome}}`, spazi interni ammessi (`{{ nome }}`). Il nome non può contenere spazi o graffe.
	static final _pattern = RegExp(r'\{\{\s*([^{}\s]+)\s*\}\}');

	/// Nomi dei parametri, nell'ordine in cui compaiono, senza doppioni.
	static List<String> paramNames(String command)
	{
		final names = <String>[];
		for (final match in _pattern.allMatches(command))
		{
			final name = match.group(1)!;
			if (!names.contains(name)) names.add(name);
		}
		return names;
	}

	/// Sostituisce i segnaposto con [values]. Quelli senza valore restano come sono.
	static String render(String command, Map<String, String> values)
	{
		return command.replaceAllMapped(_pattern, (m) => values[m.group(1)] ?? m.group(0)!);
	}

	/// Divide il comando in pezzi: (testo, null) per il testo normale,
	/// (testo, nome) per un segnaposto. Se [values] contiene il nome, il testo è il valore.
	static List<(String, String?)> segments(String command, [Map<String, String> values = const {}])
	{
		final result = <(String, String?)>[];
		var last = 0;
		for (final match in _pattern.allMatches(command))
		{
			if (match.start > last) result.add((command.substring(last, match.start), null));
			final name = match.group(1)!;
			final value = values[name];
			result.add((value == null || value.isEmpty ? match.group(0)! : value, name));
			last = match.end;
		}
		if (last < command.length) result.add((command.substring(last), null));
		return result;
	}

	/// Parametri allineati al testo del comando: uno per segnaposto, nell'ordine del testo.
	/// Le impostazioni già presenti (default, scelte) vengono mantenute.
	static List<CommandParam> syncParams(String command, List<CommandParam> existing)
	{
		final byName = {for (final p in existing) p.name: p};
		return [for (final name in paramNames(command)) byName[name] ?? CommandParam(name: name)];
	}

	/// Righe da inviare alla shell (righe vuote in fondo ignorate).
	static List<String> lines(String command)
	{
		final result = command.split(RegExp(r'\r?\n'));
		while (result.isNotEmpty && result.last.trim().isEmpty) result.removeLast();
		return result;
	}
}
