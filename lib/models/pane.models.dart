import 'package:flutter/widgets.dart';

/// Nodo dell'albero dei pannelli: un terminale (foglia) o una divisione in due.
sealed class PaneNode
{
	final String id;

	const PaneNode(this.id);
}

/// Pannello con un terminale.
/// [shellId] vuoto = shell predefinita. [cwd] = cartella in cui avviare la shell.
/// [lastCommand] = ultimo comando eseguito nel pannello (suggerito alla riapertura).
/// La sessione di terminale viva è tenuta dal controller con lo stesso id.
class PaneLeaf extends PaneNode
{
	final String shellId;
	final String? cwd;
	final String? lastCommand;

	const PaneLeaf(super.id, {this.shellId = '', this.cwd, this.lastCommand});

	PaneLeaf copyWith({String? shellId, String? Function()? cwd, String? Function()? lastCommand})
	{
		return PaneLeaf(
			id,
			shellId: shellId ?? this.shellId,
			cwd: cwd == null ? this.cwd : cwd(),
			lastCommand: lastCommand == null ? this.lastCommand : lastCommand(),
		);
	}
}

/// Divisione in due pannelli.
/// [axis] orizzontale = affiancati (sinistra/destra), verticale = uno sopra l'altro.
/// [ratio] è la parte di spazio occupata da [first] (0..1).
class PaneSplit extends PaneNode
{
	final Axis axis;
	final PaneNode first;
	final PaneNode second;
	final double ratio;

	const PaneSplit(
		super.id, {
		required this.axis,
		required this.first,
		required this.second,
		this.ratio = 0.5,
	});

	PaneSplit copyWith({PaneNode? first, PaneNode? second, double? ratio})
	{
		return PaneSplit(
			id,
			axis: axis,
			first: first ?? this.first,
			second: second ?? this.second,
			ratio: ratio ?? this.ratio,
		);
	}
}
