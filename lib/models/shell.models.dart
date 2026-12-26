/// Una shell avviabile nel terminale (es. PowerShell, cmd, Git Bash).
class ShellInfo
{
	final String id;
	final String name;
	final String executable;
	final List<String> arguments;

	/// Aggiunta a mano dall'utente (non rilevata in automatico).
	final bool isCustom;

	const ShellInfo({
		required this.id,
		required this.name,
		required this.executable,
		this.arguments = const [],
		this.isCustom = false,
	});

	Map<String, dynamic> toJson() => {'id': id, 'name': name, 'executable': executable, 'arguments': arguments};

	/// Shell personalizzata da JSON, o null se i dati non sono validi.
	static ShellInfo? fromJson(Object? json)
	{
		if (json is! Map) return null;
		final id = json['id'];
		final name = json['name'];
		final executable = json['executable'];
		if (id is! String || name is! String || executable is! String) return null;

		final rawArgs = json['arguments'];
		return ShellInfo(
			id: id,
			name: name,
			executable: executable,
			arguments: rawArgs is List ? rawArgs.whereType<String>().toList() : const [],
			isCustom: true,
		);
	}

	@override
	String toString() => 'ShellInfo($id, $executable)';
}
