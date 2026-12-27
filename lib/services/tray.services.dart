import 'package:flutter/foundation.dart';
import 'package:tray_manager/tray_manager.dart';

import 'package:splitshell/services/utils.services.dart';

/// Icona nell'area di notifica con il suo menu.
/// I riferimenti a icona, menu e voci vanno tenuti: se il garbage collector
/// li libera, l'icona sparisce.
class AppTray
{
	AppTray._();

	/// Il formato .ico serve solo a Windows.
	static String get _iconAsset => Utils.isWindows ? 'assets/app/tray.ico' : 'assets/app/logo.png';

	static TrayIcon? _icon;
	// Tenuto solo come riferimento, altrimenti il menu viene liberato.
	// ignore: unused_field
	static Menu? _menu;
	static final _items = <MenuItem>[];

	static VoidCallback? _onOpen;
	static VoidCallback? _onExit;
	static void Function(String sessionId)? _onSession;

	static bool get isReady => _icon != null;

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	static void init({required VoidCallback onOpen, required VoidCallback onExit, required void Function(String sessionId) onSession})
	{
		_onOpen = onOpen;
		_onExit = onExit;
		_onSession = onSession;

		try
		{
			final icon = TrayIcon.create();
			if (icon == null) return;
			icon.icon = ImageAsset.fromAsset(_iconAsset);
			icon.setTooltip('SplitShell');
			icon.setContextMenuTrigger(ContextMenuTrigger.rightClicked);
			icon.addListener((event)
			{
				if (event is TrayIconClickedEvent || event is TrayIconDoubleClickedEvent) _onOpen?.call();
			});
			icon.setVisible(true);
			_icon = icon;
			setSessions(const []);
		}
		catch (e)
		{
			debugPrint('Tray icon not available: $e');
		}
	}

	/// Ricostruisce il menu con l'elenco delle sessioni ([id, nome]).
	static void setSessions(List<(String, String)> sessions)
	{
		final icon = _icon;
		if (icon == null) return;

		final menu = Menu.create();
		if (menu == null) return;
		_items.clear();

		_add(menu, 'Open SplitShell', () => _onOpen?.call());
		if (sessions.isNotEmpty)
		{
			menu.addSeparator();
			for (final (id, name) in sessions) _add(menu, name, () => _onSession?.call(id));
		}
		menu.addSeparator();
		_add(menu, 'Exit', () => _onExit?.call());

		icon.setContextMenu(menu);
		_menu = menu;
	}

	static void dispose()
	{
		_icon?.dispose();
		_icon = null;
		_menu = null;
		_items.clear();
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	static void _add(Menu menu, String label, VoidCallback onClick)
	{
		final item = MenuItem.createWithLabelAndType(label, MenuItemType.normal);
		if (item == null) return;
		item.addListener((event)
		{
			if (event is MenuItemClickedEvent) onClick();
		});
		menu.addItem(item);
		_items.add(item);
	}
}
