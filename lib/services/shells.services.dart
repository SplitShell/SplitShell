import 'dart:io';

import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/services/utils.services.dart';

/// Rileva le shell installate sul sistema.
class ShellsService
{
	ShellsService._();

	/// Elenco delle shell trovate, in ordine di preferenza.
	static List<ShellInfo> detect()
	{
		if (Utils.isWindows) return _detectWindows();
		return _detectUnix();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- WINDOWS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	static List<ShellInfo> _detectWindows()
	{
		final shells = <ShellInfo>[];
		final systemRoot = Utils.env('SystemRoot') ?? r'C:\Windows';
		final system32 = Utils.joinPath([systemRoot, 'System32']);

		// PowerShell 7+
		final pwsh = Utils.findInPath('pwsh.exe') ?? _firstExisting([
			Utils.joinPath([Utils.env('ProgramFiles') ?? r'C:\Program Files', 'PowerShell', '7', 'pwsh.exe']),
		]);
		if (pwsh != null) shells.add(ShellInfo(id: 'pwsh', name: 'PowerShell 7', executable: pwsh, arguments: ['-NoLogo']));

		// Windows PowerShell 5.1
		final powershell = _firstExisting([
			Utils.joinPath([system32, 'WindowsPowerShell', 'v1.0', 'powershell.exe']),
		]);
		if (powershell != null) shells.add(ShellInfo(id: 'powershell', name: 'Windows PowerShell', executable: powershell, arguments: ['-NoLogo']));

		// Prompt dei comandi
		final cmd = _firstExisting([
			Utils.env('ComSpec') ?? '',
			Utils.joinPath([system32, 'cmd.exe']),
		]);
		if (cmd != null) shells.add(ShellInfo(id: 'cmd', name: 'Command Prompt', executable: cmd));

		// Git Bash
		final gitBash = _firstExisting([
			Utils.joinPath([Utils.env('ProgramFiles') ?? r'C:\Program Files', 'Git', 'bin', 'bash.exe']),
			Utils.joinPath([Utils.env('ProgramFiles(x86)') ?? r'C:\Program Files (x86)', 'Git', 'bin', 'bash.exe']),
			Utils.joinPath([Utils.env('LOCALAPPDATA') ?? '', 'Programs', 'Git', 'bin', 'bash.exe']),
		]);
		if (gitBash != null) shells.add(ShellInfo(id: 'gitbash', name: 'Git Bash', executable: gitBash, arguments: ['--login', '-i']));

		// WSL
		final wsl = _firstExisting([
			Utils.joinPath([system32, 'wsl.exe']),
		]);
		if (wsl != null) shells.add(ShellInfo(id: 'wsl', name: 'WSL', executable: wsl));

		return shells;
	}

	// -------------------------- //
	// -------------------------- //
	// ---------- UNIX ---------- //
	// -------------------------- //
	// -------------------------- //

	static List<ShellInfo> _detectUnix()
	{
		final shells = <ShellInfo>[];
		final seen = <String>{};
		// Voci di /etc/shells che non sono shell da usare qui (limitate, finte o multiplexer).
		const excluded = {'rbash', 'rzsh', 'git-shell', 'nologin', 'false', 'tmux', 'screen', 'systemd-home-fallback-shell'};

		void add(String path)
		{
			if (path.isEmpty || !File(path).existsSync()) return;
			final name = path.split('/').last;
			// Un nome solo una volta: /etc/shells elenca sia /bin/bash sia /usr/bin/bash.
			if (excluded.contains(name) || !seen.add(name)) return;
			// Su macOS i terminali aprono shell di login; su Linux no (l'ambiente arriva dalla sessione).
			shells.add(ShellInfo(id: name, name: name, executable: path, arguments: Utils.isMacOS ? const ['-l'] : const []));
		}

		// Shell dell'utente per prima
		add(Utils.env('SHELL') ?? '');

		final etcShells = File('/etc/shells');
		if (etcShells.existsSync())
		{
			for (final line in etcShells.readAsLinesSync())
			{
				final path = line.trim();
				if (path.isEmpty || path.startsWith('#')) continue;
				add(path);
			}
		}

		add('/bin/bash');
		add('/bin/sh');
		return shells;
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- UTILS ---------- //
	// --------------------------- //
	// --------------------------- //

	static String? _firstExisting(List<String> paths)
	{
		for (final path in paths)
		{
			if (path.isNotEmpty && File(path).existsSync()) return path;
		}
		return null;
	}
}
