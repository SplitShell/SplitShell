import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

import 'package:splitshell/services/utils.services.dart';

void main()
{
	Terminal open(String output) => Terminal(maxLines: 100)..resize(20, 10)..write(output);
	BufferRange rows(int from, int to) => BufferRangeLine(CellOffset(0, from), CellOffset(20, to));

	test('copia: gli spazi disegnati spostando il cursore restano', ()
	{
		final terminal = open('\$\x1b[1Cgit log\r\n\x1b[4Cindent\r\na\x1b[10Gb');
		expect(terminal.buffer.getText(rows(0, 2)), '\$ git log\n    indent\na        b');
	});

	test('copia: niente spazi a fine riga, righe vuote mantenute', ()
	{
		final terminal = open('one   \r\n\r\ntwo                 \r\nthree');
		expect(terminal.buffer.getText(rows(0, 3)), 'one\n\ntwo\nthree');
		// Lo spazio scelto apposta alla fine della selezione resta.
		expect(terminal.buffer.getText(BufferRangeLine(const CellOffset(0, 0), const CellOffset(4, 0))), 'one ');
	});

	test('copia: una riga andata a capo resta una riga', ()
	{
		const long = 'abcdefghij klmnopqr  stuvwxyz';
		expect(open(long).buffer.getText(rows(0, 1)), long);
		// ConPTY cancella il resto della riga dopo averla scritta.
		expect(open('$long\x1b[K').buffer.getText(rows(0, 1)), long);
	});

	test('copia: le righe riempite di spazi fino al bordo restano separate', ()
	{
		// ConPTY manda le righe piene una dopo l'altra, senza a capo.
		final rowsOfSpaces = ['CREATE one;', 'ALTER two;', 'GRANT three;'].map((row) => row.padRight(20)).join();
		expect(open(rowsOfSpaces).buffer.getText(rows(0, 2)), 'CREATE one;\nALTER two;\nGRANT three;');
	});

	test('copia: righe riscritte sopra un testo andato a capo', ()
	{
		final terminal = open('x' * 60);
		terminal.write('\x1b[Hone\x1b[K\r\ntwo\x1b[K\r\nthree\x1b[K');
		expect(terminal.buffer.getText(rows(0, 2)), 'one\ntwo\nthree');
	});

	test('copia: i caratteri larghi non aggiungono spazi', ()
	{
		expect(open('a世界b').buffer.getText(rows(0, 0)), 'a世界b');
	});

	test('copia e incolla: gli a capo sono quelli del sistema, poi diventano Invio', ()
	{
		final terminal = open('one\r\ntwo');
		final sent = <String>[];
		terminal.onOutput = sent.add;
		final text = terminal.clipboardText(rows(0, 1));
		expect(text, Utils.isWindows ? 'one\r\ntwo' : 'one\ntwo');
		terminal.paste(text);
		terminal.paste('a\nb');
		expect(sent, ['one\rtwo', 'a\rb']);
	});
}
