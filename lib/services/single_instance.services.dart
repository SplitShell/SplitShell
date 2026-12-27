import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Una sola istanza dell'app (su Linux una per utente).
/// La prima istanza resta in ascolto su una porta locale (su Linux un socket con nome); le successive le chiedono
/// di mostrarsi e poi si chiudono.
class SingleInstance
{
	SingleInstance._();

	static const _port = 47391;
	static const _showMessage = 'splitshell:show';
	static const _quitMessage = 'splitshell:quit';
	static const _okMessage = 'splitshell:ok';

	static ServerSocket? _server;

	/// Chiamato quando un'altra istanza chiede di mostrare questa.
	static VoidCallback? onActivate;

	/// Chiamato quando si chiede di chiudere l'app (`splitshell --quit`).
	static VoidCallback? onQuit;

	/// Su Linux più utenti possono usare lo stesso computer: una porta sarebbe in comune.
	/// La `@` indica un socket astratto, che sparisce da solo con il processo.
	static InternetAddress get _address => Platform.isLinux
		? InternetAddress('@app.splitshell-${Platform.environment['USER'] ?? Platform.environment['HOME'] ?? ''}', type: InternetAddressType.unix)
		: InternetAddress.loopbackIPv4;

	static int get _addressPort => Platform.isLinux ? 0 : _port;

	/// True se questa è la prima istanza (e quindi deve continuare).
	static Future<bool> acquire() async
	{
		try
		{
			final server = await ServerSocket.bind(_address, _addressPort);
			server.listen(_onClient);
			_server = server;
			return true;
		}
		on SocketException
		{
			// Porta occupata: di solito è un altro SplitShell. Gli chiediamo di mostrarsi.
			if (await _send(_showMessage)) return false;
			// La porta è usata da un altro programma: si prosegue senza controllo.
			return true;
		}
	}

	/// Chiede all'istanza aperta (se c'è) di chiudersi.
	static Future<void> requestQuit() => _send(_quitMessage);

	static Future<void> release() async => _server?.close();

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	static void _onClient(Socket socket)
	{
		socket.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter()).listen(
			(line)
			{
				final message = line.trim();
				if (message != _showMessage && message != _quitMessage) return;
				socket.write('$_okMessage\n');
				socket.flush().whenComplete(socket.close);
				(message == _quitMessage ? onQuit : onActivate)?.call();
			},
			onError: (Object _) => socket.destroy(),
		);
	}

	static Future<bool> _send(String message) async
	{
		try
		{
			final socket = await Socket.connect(_address, _addressPort, timeout: const Duration(seconds: 1));
			socket.write('$message\n');
			await socket.flush();
			final reply = await socket.cast<List<int>>().transform(utf8.decoder).first.timeout(const Duration(seconds: 2));
			socket.destroy();
			return reply.trim().startsWith(_okMessage);
		}
		catch (_)
		{
			return false;
		}
	}
}
