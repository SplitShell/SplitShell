import 'package:flutter/material.dart';

import 'package:splitshell/screens/frame.screens.dart';

/// Chiave del Navigator: serve a mostrare dialoghi da fuori dei widget
/// (es. chiusura della finestra, uscita dal menu dell'icona).
final navigatorKey = GlobalKey<NavigatorState>();

/// Rotte dell'app (Navigator semplice, senza pacchetti esterni).
/// Le tre sezioni (Sessions, Saved commands, Settings) vivono tutte in [FrameScreen].
class AppRoutes
{
	AppRoutes._();

	static const home = '/';

	static Route<dynamic>? onGenerateRoute(RouteSettings route)
	{
		return switch (route.name)
		{
			home => PageRouteBuilder(settings: route, pageBuilder: (_, _, _) => const FrameScreen()),
			_ => null,
		};
	}
}
