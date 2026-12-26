import 'package:splitshell/services/utils.services.dart';

/// Un comando salvato dall'utente.
/// [command] può contenere più righe e segnaposto come `{{nome}}`.
/// [category] è la "collection" mostrata nell'interfaccia.
class SavedCommand
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	final String id;
	final String name;
	final String category;
	final String command;
	final List<CommandParam> params;

	/// Shell in cui eseguire il comando. Vuoto = shell predefinita.
	final String shellId;

	static const noCategory = 'Uncategorized';

	const SavedCommand({
		required this.id,
		required this.name,
		required this.command,
		this.category = '',
		this.params = const [],
		this.shellId = '',
	});

	/// Nuovo comando vuoto.
	factory SavedCommand.blank({String category = ''}) => SavedCommand(id: Utils.newId('cmd'), name: 'New command', command: '', category: category);

	/// Categoria da mostrare (mai vuota).
	String get categoryLabel => category.trim().isEmpty ? noCategory : category.trim();

	CommandParam? param(String name) => params.where((p) => p.name == name).firstOrNull;

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	SavedCommand copyWith({
		String? name,
		String? category,
		String? command,
		List<CommandParam>? params,
		String? shellId,
	})
	{
		return SavedCommand(
			id: id,
			name: name ?? this.name,
			category: category ?? this.category,
			command: command ?? this.command,
			params: params ?? this.params,
			shellId: shellId ?? this.shellId,
		);
	}

	Map<String, dynamic> toJson() => {
		'id': id,
		'name': name,
		'category': category,
		'command': command,
		'params': [for (final p in params) p.toJson()],
		'shellId': shellId,
	};

	/// Restituisce null se i dati non sono validi.
	static SavedCommand? fromJson(Object? json)
	{
		if (json is! Map) return null;
		final id = json['id'];
		final name = json['name'];
		final command = json['command'];
		if (id is! String || name is! String || command is! String) return null;

		final rawParams = json['params'];
		return SavedCommand(
			id: id,
			name: name,
			command: command,
			category: json['category'] is String ? json['category'] as String : '',
			params: rawParams is List ? rawParams.map(CommandParam.fromJson).whereType<CommandParam>().toList() : const [],
			shellId: json['shellId'] is String ? json['shellId'] as String : '',
		);
	}

	@override
	bool operator ==(Object other) => other is SavedCommand && _same(toJson(), other.toJson());

	@override
	int get hashCode => Object.hash(id, name, command);

	static bool _same(Object? a, Object? b)
	{
		if (a is Map && b is Map)
		{
			if (a.length != b.length) return false;
			for (final key in a.keys) if (!b.containsKey(key) || !_same(a[key], b[key])) return false;
			return true;
		}
		if (a is List && b is List)
		{
			if (a.length != b.length) return false;
			for (var i = 0; i < a.length; i++) if (!_same(a[i], b[i])) return false;
			return true;
		}
		return a == b;
	}
}

/// Tipo di un parametro: decide il campo mostrato quando si esegue il comando.
enum ParamType
{
	text('Text'),
	number('Number'),
	choice('Choice'),
	folder('Folder');

	final String label;

	const ParamType(this.label);

	static ParamType fromName(Object? name) => ParamType.values.where((t) => t.name == name).firstOrNull ?? ParamType.text;
}

/// Parametro dinamico di un comando (segnaposto `{{name}}`).
/// [label] è il testo mostrato (vuoto = [name]). [choices] serve per [ParamType.choice].
class CommandParam
{
	final String name;
	final String label;
	final ParamType type;
	final String defaultValue;
	final List<String> choices;

	const CommandParam({
		required this.name,
		this.label = '',
		this.type = ParamType.text,
		this.defaultValue = '',
		this.choices = const [],
	});

	String get displayLabel => label.trim().isEmpty ? name : label.trim();

	CommandParam copyWith({String? label, ParamType? type, String? defaultValue, List<String>? choices})
	{
		return CommandParam(
			name: name,
			label: label ?? this.label,
			type: type ?? this.type,
			defaultValue: defaultValue ?? this.defaultValue,
			choices: choices ?? this.choices,
		);
	}

	Map<String, dynamic> toJson() => {'name': name, 'label': label, 'type': type.name, 'defaultValue': defaultValue, 'choices': choices};

	static CommandParam? fromJson(Object? json)
	{
		if (json is! Map || json['name'] is! String) return null;
		final rawChoices = json['choices'];
		final choices = rawChoices is List ? rawChoices.whereType<String>().toList() : const <String>[];
		return CommandParam(
			name: json['name'] as String,
			label: json['label'] is String ? json['label'] as String : '',
			// Vecchi comandi senza tipo: con delle scelte diventano "choice".
			type: json['type'] == null && choices.isNotEmpty ? ParamType.choice : ParamType.fromName(json['type']),
			defaultValue: json['defaultValue'] is String ? json['defaultValue'] as String : '',
			choices: choices,
		);
	}
}
