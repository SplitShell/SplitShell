import 'package:flutter/widgets.dart';

import 'package:splitshell/models/pane.models.dart';
import 'package:splitshell/services/utils.services.dart';

/// Operazioni pure (senza stato) sull'albero dei pannelli.
class PaneTree
{
	PaneTree._();

	static const _eps = 1e-6;

	/// Albero in JSON (id, shell e cartella di ogni pannello).
	static Map<String, dynamic> toJson(PaneNode node)
	{
		return switch (node)
		{
			PaneLeaf() => {'type': 'leaf', 'id': node.id, 'shellId': node.shellId, 'cwd': node.cwd, 'lastCommand': node.lastCommand},
			PaneSplit() => {
				'type': 'split',
				'id': node.id,
				'axis': node.axis.name,
				'ratio': node.ratio,
				'first': toJson(node.first),
				'second': toJson(node.second),
			},
		};
	}

	/// Ricostruisce l'albero da JSON. Le parti non valide vengono scartate;
	/// null se non resta niente. Gli id mancanti vengono generati.
	static PaneNode? fromJson(Object? json)
	{
		if (json is! Map) return null;

		String idOr(String prefix) => json['id'] is String ? json['id'] as String : Utils.newId(prefix);

		switch (json['type'])
		{
			case 'leaf':
				return PaneLeaf(
					idOr('pane'),
					shellId: json['shellId'] is String ? json['shellId'] as String : '',
					cwd: json['cwd'] is String ? json['cwd'] as String : null,
					lastCommand: json['lastCommand'] is String ? json['lastCommand'] as String : null,
				);
			case 'split':
				final first = fromJson(json['first']);
				final second = fromJson(json['second']);
				if (first == null) return second;
				if (second == null) return first;

				final axis = Axis.values.where((a) => a.name == json['axis']).firstOrNull ?? Axis.horizontal;
				final ratio = json['ratio'] is num ? (json['ratio'] as num).toDouble().clamp(0.1, 0.9) : 0.5;
				return PaneSplit(idOr('split'), axis: axis, first: first, second: second, ratio: ratio);
		}
		return null;
	}

	/// Il terminale con id [id], o null.
	static PaneLeaf? findLeaf(PaneNode node, String id)
	{
		return switch (node)
		{
			PaneLeaf() => node.id == id ? node : null,
			PaneSplit() => findLeaf(node.first, id) ?? findLeaf(node.second, id),
		};
	}

	/// Applica [change] a ogni terminale.
	static PaneNode mapLeaves(PaneNode node, PaneLeaf Function(PaneLeaf leaf) change)
	{
		return switch (node)
		{
			PaneLeaf() => change(node),
			PaneSplit() => node.copyWith(first: mapLeaves(node.first, change), second: mapLeaves(node.second, change)),
		};
	}

	/// Id dei terminali, da sinistra a destra / dall'alto in basso.
	static List<String> leaves(PaneNode node)
	{
		return switch (node)
		{
			PaneLeaf() => [node.id],
			PaneSplit() => [...leaves(node.first), ...leaves(node.second)],
		};
	}

	/// Sostituisce il nodo [id] con [replacement].
	static PaneNode replace(PaneNode node, String id, PaneNode replacement)
	{
		if (node.id == id) return replacement;
		return switch (node)
		{
			PaneLeaf() => node,
			PaneSplit() => node.copyWith(
				first: replace(node.first, id, replacement),
				second: replace(node.second, id, replacement),
			),
		};
	}

	/// Rimuove il nodo [id]: la sua divisione viene sostituita dal fratello.
	/// Restituisce null se [id] era la radice.
	static PaneNode? remove(PaneNode node, String id)
	{
		if (node.id == id) return null;
		if (node is! PaneSplit) return node;
		if (node.first.id == id) return node.second;
		if (node.second.id == id) return node.first;
		return node.copyWith(first: remove(node.first, id), second: remove(node.second, id));
	}

	/// Il nodo che sta accanto a [id] nella stessa divisione.
	static PaneNode? siblingOf(PaneNode node, String id)
	{
		if (node is! PaneSplit) return null;
		if (node.first.id == id) return node.second;
		if (node.second.id == id) return node.first;
		return siblingOf(node.first, id) ?? siblingOf(node.second, id);
	}

	static PaneNode setRatio(PaneNode node, String splitId, double ratio)
	{
		if (node is! PaneSplit) return node;
		if (node.id == splitId) return node.copyWith(ratio: ratio);
		return node.copyWith(
			first: setRatio(node.first, splitId, ratio),
			second: setRatio(node.second, splitId, ratio),
		);
	}

	/// Posizione di ogni terminale in un'area [area] (default 1x1).
	static Map<String, Rect> layout(PaneNode node, [Rect area = const Rect.fromLTWH(0, 0, 1, 1)])
	{
		final result = <String, Rect>{};

		void visit(PaneNode n, Rect r)
		{
			switch (n)
			{
				case PaneLeaf():
					result[n.id] = r;
				case PaneSplit():
					if (n.axis == Axis.horizontal)
					{
						final split = r.left + r.width * n.ratio;
						visit(n.first, Rect.fromLTRB(r.left, r.top, split, r.bottom));
						visit(n.second, Rect.fromLTRB(split, r.top, r.right, r.bottom));
					}
					else
					{
						final split = r.top + r.height * n.ratio;
						visit(n.first, Rect.fromLTRB(r.left, r.top, r.right, split));
						visit(n.second, Rect.fromLTRB(r.left, split, r.right, r.bottom));
					}
			}
		}

		visit(node, area);
		return result;
	}

	/// Il terminale più vicino a [fromId] nella direzione [direction], o null.
	static String? neighbor(PaneNode root, String fromId, AxisDirection direction)
	{
		final rects = layout(root);
		final from = rects[fromId];
		if (from == null) return null;

		String? best;
		var bestDistance = double.infinity;
		var bestOffset = double.infinity;

		for (final entry in rects.entries)
		{
			if (entry.key == fromId) continue;
			final r = entry.value;

			final double distance;
			final bool overlaps;
			final double offset;
			switch (direction)
			{
				case AxisDirection.right:
					distance = r.left - from.right;
					overlaps = _overlap(r.top, r.bottom, from.top, from.bottom);
					offset = (r.center.dy - from.center.dy).abs();
				case AxisDirection.left:
					distance = from.left - r.right;
					overlaps = _overlap(r.top, r.bottom, from.top, from.bottom);
					offset = (r.center.dy - from.center.dy).abs();
				case AxisDirection.down:
					distance = r.top - from.bottom;
					overlaps = _overlap(r.left, r.right, from.left, from.right);
					offset = (r.center.dx - from.center.dx).abs();
				case AxisDirection.up:
					distance = from.top - r.bottom;
					overlaps = _overlap(r.left, r.right, from.left, from.right);
					offset = (r.center.dx - from.center.dx).abs();
			}

			if (distance < -_eps || !overlaps) continue;
			final closer = distance < bestDistance - _eps;
			final sameDistance = (distance - bestDistance).abs() <= _eps;
			if (closer || (sameDistance && offset < bestOffset))
			{
				best = entry.key;
				bestDistance = distance;
				bestOffset = offset;
			}
		}
		return best;
	}

	static bool _overlap(double aStart, double aEnd, double bStart, double bEnd) => aStart < bEnd - _eps && aEnd > bStart + _eps;
}
