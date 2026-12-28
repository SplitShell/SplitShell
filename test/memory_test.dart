import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/src/ui/paragraph_cache.dart';
import 'package:xterm/xterm.dart';

void main()
{
	/// Tutte le celle di una riga, compresi colori e attributi.
	List<(int, int, int, int)> cells(BufferLine line)
	{
		final data = CellData.empty();
		return [
			for (var i = 0; i < line.length; i++)
				() { line.getCellData(i, data); return (data.foreground, data.background, data.flags, data.content); }(),
		];
	}

	test('righe compatte: stesse celle, anche scrivendoci sopra dopo', ()
	{
		final random = Random(7);
		// Un solo byte, due byte (cornici, larghi) e oltre (emoji).
		const alphabets = [['a', 'Z', ' ', 'é', '~'], ['─', '✓', 'x', '語'], ['😀', '語', 'q', '│']];

		for (var round = 0; round < 600; round++)
		{
			final width = 1 + random.nextInt(150);
			final line = BufferLine(width);
			final expected = List.filled(width, (0, 0, 0, 0));
			final style = CursorStyle();
			final alphabet = alphabets[round % 3];

			void change()
			{
				for (var n = random.nextInt(60); n > 0; n--)
				{
					final i = random.nextInt(width);
					if (random.nextInt(4) == 0)
					{
						style.foreground = random.nextBool() ? 0 : random.nextInt(1 << 27);
						style.background = random.nextBool() ? 0 : random.nextInt(1 << 27);
						style.attrs = random.nextInt(3);
					}
					if (random.nextInt(4) == 0)
					{
						line.eraseCell(i, style);
						expected[i] = (style.foreground, style.background, style.attrs, 0);
						continue;
					}
					final char = alphabet[random.nextInt(alphabet.length)].runes.first;
					final cellWidth = char > 0x2fff ? 2 : 1;
					line.setCell(i, char, cellWidth, style);
					expected[i] = (style.foreground, style.background, style.attrs, char | cellWidth << CellContent.widthShift);
				}
			}

			for (var step = 0; step < 3; step++)
			{
				change();
				expect(cells(line), expected);
				line.pack();
				expect(cells(line), expected);
				for (var i = 0; i < width; i++)
				{
					expect((line.getForeground(i), line.getBackground(i), line.getAttributes(i), line.getContent(i)), expected[i]);
				}
			}
		}
	});

	test('storico compatto: testo e colori restano dopo scorrimento e ridimensionamenti', ()
	{
		final terminal = Terminal(maxLines: 5000)..resize(80, 20);
		for (var i = 0; i < 300; i++) { terminal.write('\x1b[3${i % 8}mriga $i\x1b[0m ${'testo lungo ' * 8}è 語 fine\r\n'); }
		String text() => terminal.buffer.getText();
		final before = text();
		final colors = [for (var i = 0; i < 300; i++) 'riga $i '];
		for (final width in [30, 133, 47, 80])
		{
			terminal.resize(width, 20);
			expect(text(), before, reason: 'larghezza $width');
		}
		for (var i = 0, y = 0; i < terminal.buffer.lines.length; i++)
		{
			final line = terminal.buffer.lines[i];
			if (y >= colors.length || !line.getText().startsWith(colors[y])) continue;
			expect(line.getForeground(0) & CellColor.valueMask, y % 8);
			expect(line.getForeground(60), 0);
			y++;
			if (y == colors.length) return;
		}
		fail('righe mancanti');
	});

	testWidgets('cache dei caratteri: in comune, limitata e liberata con l\'ultimo terminale', (WidgetTester tester) async
	{
		const style = TerminalStyle(fontSize: 13);
		final a = ParagraphCache.acquire(style, TextScaler.noScaling);
		final b = ParagraphCache.acquire(const TerminalStyle(fontSize: 13), TextScaler.noScaling);
		final other = ParagraphCache.acquire(const TerminalStyle(fontSize: 14), TextScaler.noScaling);
		expect(identical(a, b), isTrue);
		expect(identical(a, other), isFalse);

		final first = a.performAndCacheLayout('x', style.toTextStyle(), TextScaler.noScaling, -1);
		for (var i = 0; i < ParagraphCache.generationSize * 3; i++)
		{
			b.performAndCacheLayout('x', style.toTextStyle(), TextScaler.noScaling, i);
			// Usato di continuo: non viene mai scartato.
			expect(identical(a.getLayoutFromCache(-1), first), isTrue);
		}
		expect(a.length, lessThanOrEqualTo(ParagraphCache.generationSize * 2));
		expect(first.debugDisposed, isFalse);

		a.release();
		expect(first.debugDisposed, isFalse);
		b.release();
		expect(first.debugDisposed, isTrue);
		other.release();
	});
}
