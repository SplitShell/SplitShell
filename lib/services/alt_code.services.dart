import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

/// Codici ALT di Windows (es. ALT+126 sul tastierino = `~`).
///
/// Windows compone il carattere da solo, ma lo invia sul canale di input testo di Flutter,
/// che il terminale non usa (legge solo i tasti): qui lo si ricompone dai tasti premuti.
class AltCodeComposer
{
	static final _digits = {
		PhysicalKeyboardKey.numpad0: '0',
		PhysicalKeyboardKey.numpad1: '1',
		PhysicalKeyboardKey.numpad2: '2',
		PhysicalKeyboardKey.numpad3: '3',
		PhysicalKeyboardKey.numpad4: '4',
		PhysicalKeyboardKey.numpad5: '5',
		PhysicalKeyboardKey.numpad6: '6',
		PhysicalKeyboardKey.numpad7: '7',
		PhysicalKeyboardKey.numpad8: '8',
		PhysicalKeyboardKey.numpad9: '9',
	};

	String _code = '';

	/// Da chiamare per ogni tasto, prima delle scorciatoie. Restituisce:
	/// - null: il tasto non fa parte di un codice ALT;
	/// - testo vuoto: tasto gestito, codice non ancora completo;
	/// - altrimenti il carattere da inserire (al rilascio di ALT).
	String? handle(KeyEvent event)
	{
		final isAlt = event.logicalKey == LogicalKeyboardKey.altLeft || event.logicalKey == LogicalKeyboardKey.altRight;
		if (isAlt)
		{
			// Tenendo premuto ALT il tasto si ripete: il codice non va perso.
			if (event is KeyRepeatEvent) return null;
			final code = _code;
			_code = '';
			return event is KeyUpEvent && code.isNotEmpty ? decode(code) : null;
		}

		if (event is KeyUpEvent) return null;

		// Tasto fisico: con Bloc Num spento il tasto logico sarebbe una freccia.
		final digit = _digits[event.physicalKey];
		final keyboard = HardwareKeyboard.instance;
		if (digit == null || !keyboard.isAltPressed || keyboard.isControlPressed)
		{
			_code = '';
			return null;
		}
		if (event is KeyDownEvent) _code += digit;
		return '';
	}

	/// Carattere di un codice ALT, come fa Windows: con lo zero davanti (`0126`) usa
	/// la tabella ANSI, senza (`126`) quella OEM. Conta solo il valore modulo 256.
	static String decode(String code)
	{
		final value = code.codeUnits.fold(0, (total, unit) => (total * 10 + unit - 0x30) % 256);
		if (value == 0) return '';
		final ansi = code.startsWith('0');
		// ASCII: uguale in tutte le tabelle.
		if (value >= 0x20 && value < 0x7f) return String.fromCharCode(value);
		return _Win32.instance.decodeByte(value, ansi: ansi);
	}
}

/// Conversione dalle tabelle di caratteri di Windows.
class _Win32
{
	static final instance = _Win32._();

	static const _utf8 = 65001;
	static const _useGlyphChars = 0x4;

	final int Function() _ansiCodePage;
	final int Function() _oemCodePage;
	final int Function(int, int, Pointer<Uint8>, int, Pointer<Uint16>, int) _multiByteToWideChar;

	_Win32._() : this._from(DynamicLibrary.open('kernel32.dll'));

	_Win32._from(DynamicLibrary lib)
		: _ansiCodePage = lib.lookupFunction<Uint32 Function(), int Function()>('GetACP'),
			_oemCodePage = lib.lookupFunction<Uint32 Function(), int Function()>('GetOEMCP'),
			_multiByteToWideChar = lib.lookupFunction<
				Int32 Function(Uint32, Uint32, Pointer<Uint8>, Int32, Pointer<Uint16>, Int32),
				int Function(int, int, Pointer<Uint8>, int, Pointer<Uint16>, int)
			>('MultiByteToWideChar');

	String decodeByte(int value, {required bool ansi})
	{
		var codePage = ansi ? _ansiCodePage() : _oemCodePage();
		// Windows impostato su UTF-8: un byte da solo non è un carattere, si usano le tabelle occidentali.
		if (codePage == _utf8) codePage = ansi ? 1252 : 850;

		return using((arena)
		{
			final input = arena<Uint8>()..value = value;
			final output = arena<Uint16>(2);
			// Tabella OEM: i codici sotto 32 sono simboli (es. ALT+1 = ☺), non caratteri di controllo.
			final length = _multiByteToWideChar(codePage, ansi ? 0 : _useGlyphChars, input, 1, output, 2);
			return String.fromCharCodes(output.asTypedList(length));
		});
	}
}
