import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Una sola istanza dell'app per macchina.
/// La prima istanza resta in ascolto su una porta locale; le successive le chiedono
/// di mostrarsi e poi si chiudono.
class SingleInstance
{
	SingleInstance._();

	static const _port = 47391;
	static const _showMessage = 'splitshell:show';
	static const _okMessage = 'splitshell:ok';

	static ServerSocket? _server;

	/// Chiamato quando un'altra istanza chiede di mostrare questa.
	static VoidCallback? onActivate;

	/// True se questa è la prima istanza (e quindi deve continuare).
	static Future<bool> acquire() async
	{
		try
		{
			final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, _port);
			server.listen(_onClient);
			_server = server;
			return true;
		}
		on SocketException
		{
			// Porta occupata: di solito è un altro SplitShell. Gli chiediamo di mostrarsi.
			if (await _askToShow()) return false;
			// La porta è usata da un altro programma: si prosegue senza controllo.
			return true;
		}
	}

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
				if (line.trim() != _showMessage) return;
				socket.write('$_okMessage\n');
				socket.flush().whenComplete(socket.close);
				onActivate?.call();
			},
			onError: (Object _) => socket.destroy(),
		);
	}

	static Future<bool> _askToShow() async
	{
		try
		{
			final socket = await Socket.connect(InternetAddress.loopbackIPv4, _port, timeout: const Duration(seconds: 1));
			socket.write('$_showMessage\n');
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
