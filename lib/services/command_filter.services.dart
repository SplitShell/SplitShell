import 'package:splitshell/models/command.models.dart';

/// Ricerca e raggruppamento dei comandi salvati.
class CommandFilter
{
	CommandFilter._();

	/// Comandi che contengono [query] in nome, categoria o comando.
	static List<SavedCommand> search(List<SavedCommand> commands, String query)
	{
		final q = query.trim().toLowerCase();
		if (q.isEmpty) return commands;

		return commands.where((c) =>
			c.name.toLowerCase().contains(q) ||
			c.categoryLabel.toLowerCase().contains(q) ||
			c.command.toLowerCase().contains(q)).toList();
	}

	/// Raggruppa per categoria. Categorie in ordine alfabetico ("Senza categoria" in fondo),
	/// comandi ordinati per nome.
	static Map<String, List<SavedCommand>> groupByCategory(List<SavedCommand> commands)
	{
		final groups = <String, List<SavedCommand>>{};
		for (final command in commands) groups.putIfAbsent(command.categoryLabel, () => []).add(command);

		final keys = groups.keys.toList()..sort((a, b)
		{
			if (a == SavedCommand.noCategory) return 1;
			if (b == SavedCommand.noCategory) return -1;
			return a.toLowerCase().compareTo(b.toLowerCase());
		});

		return {
			for (final key in keys) key: groups[key]!..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
		};
	}

	/// Categorie già usate (senza "Senza categoria"), in ordine alfabetico.
	static List<String> categories(List<SavedCommand> commands)
	{
		final set = <String>{};
		for (final command in commands) if (command.category.trim().isNotEmpty) set.add(command.category.trim());
		return set.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
	}
}
