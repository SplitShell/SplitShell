import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:splitshell/models/pane.models.dart';
import 'package:splitshell/services/pane_tree.services.dart';

void main()
{
	// Layout di prova:
	// +-----+-----+
	// |     |  b  |
	// |  a  +-----+
	// |     |  c  |
	// +-----+-----+
	const tree = PaneSplit(
		's1',
		axis: Axis.horizontal,
		first: PaneLeaf('a'),
		second: PaneSplit('s2', axis: Axis.vertical, first: PaneLeaf('b'), second: PaneLeaf('c')),
	);

	test('leaves in ordine', ()
	{
		expect(PaneTree.leaves(tree), ['a', 'b', 'c']);
	});

	test('split di un pannello', ()
	{
		const split = PaneSplit('s3', axis: Axis.horizontal, first: PaneLeaf('a'), second: PaneLeaf('d'));
		final result = PaneTree.replace(tree, 'a', split);
		expect(PaneTree.leaves(result), ['a', 'd', 'b', 'c']);
	});

	test('rimozione: il fratello prende il posto della divisione', ()
	{
		final result = PaneTree.remove(tree, 'b')!;
		expect(PaneTree.leaves(result), ['a', 'c']);
		expect(result, isA<PaneSplit>());
		expect((result as PaneSplit).second, isA<PaneLeaf>());
	});

	test('rimozione ultimo pannello', ()
	{
		expect(PaneTree.remove(const PaneLeaf('a'), 'a'), isNull);
	});

	test('fratello', ()
	{
		expect(PaneTree.siblingOf(tree, 'b')!.id, 'c');
		expect(PaneTree.siblingOf(tree, 'a')!.id, 's2');
		expect(PaneTree.siblingOf(const PaneLeaf('a'), 'a'), isNull);
	});

	test('ratio', ()
	{
		final result = PaneTree.setRatio(tree, 's2', 0.3) as PaneSplit;
		expect((result.second as PaneSplit).ratio, 0.3);
		expect(result.ratio, 0.5);
	});

	test('layout', ()
	{
		final rects = PaneTree.layout(tree);
		expect(rects['a'], const Rect.fromLTRB(0, 0, 0.5, 1));
		expect(rects['b'], const Rect.fromLTRB(0.5, 0, 1, 0.5));
		expect(rects['c'], const Rect.fromLTRB(0.5, 0.5, 1, 1));
	});

	test('pannello vicino per direzione', ()
	{
		expect(PaneTree.neighbor(tree, 'a', AxisDirection.right), 'b');
		expect(PaneTree.neighbor(tree, 'b', AxisDirection.down), 'c');
		expect(PaneTree.neighbor(tree, 'c', AxisDirection.up), 'b');
		expect(PaneTree.neighbor(tree, 'c', AxisDirection.left), 'a');
		expect(PaneTree.neighbor(tree, 'a', AxisDirection.left), isNull);
		expect(PaneTree.neighbor(tree, 'b', AxisDirection.up), isNull);
	});
}
