import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import 'package:splitshell/services/utils.services.dart';

/// Controlla se in una shell sta girando un comando.
/// - Windows: processi figli che non sono shell.
/// - Linux: processo in primo piano nel terminale (`/proc`).
/// - Altrove risponde sempre false.
class ProcessService
{
	ProcessService._();

	/// Processi che fanno parte della shell stessa, non di un comando.
	static const _shellNames = {
		'bash.exe',
		'sh.exe',
		'zsh.exe',
		'powershell.exe',
		'pwsh.exe',
		'cmd.exe',
		'conhost.exe',
		'openconsole.exe',
		'wsl.exe',
		'wslhost.exe',
		'mintty.exe',
	};

	/// True se sotto la shell con [pid] gira almeno un processo che non è una shell.
	static bool hasRunningCommand(int pid)
	{
		if (Utils.isLinux) return _foregroundCommand(pid) != null;
		if (!Platform.isWindows) return false;

		final List<_ProcessInfo> processes;
		try
		{
			processes = _snapshot();
		}
		catch (_)
		{
			return false;
		}

		final children = <int, List<_ProcessInfo>>{};
		for (final p in processes) children.putIfAbsent(p.parentPid, () => []).add(p);

		final queue = [pid];
		final seen = <int>{pid};
		while (queue.isNotEmpty)
		{
			final current = queue.removeLast();
			for (final child in children[current] ?? const <_ProcessInfo>[])
			{
				if (!seen.add(child.pid)) continue;
				if (!_shellNames.contains(child.name.toLowerCase())) return true;
				queue.add(child.pid);
			}
		}
		return false;
	}

	/// Cartella corrente della shell con [pid] (o della shell aperta al suo interno). Solo Linux, altrimenti null.
	static String? currentDirectory(int pid)
	{
		if (!Utils.isLinux) return null;
		return _linkTarget('/proc/${_innermostShell(pid)}/cwd') ?? _linkTarget('/proc/$pid/cwd');
	}

	// --------------------------- //
	// --------------------------- //
	// ---------- LINUX ---------- //
	// --------------------------- //
	// --------------------------- //

	static const _unixShells = {'bash', 'sh', 'dash', 'zsh', 'fish', 'ksh', 'tcsh', 'csh', 'nu', 'pwsh'};

	/// PID del comando in primo piano nel terminale della shell [pid], o null se la shell aspetta un comando.
	static int? _foregroundCommand(int pid)
	{
		final foreground = _foregroundGroup(pid);
		if (foreground == null || foreground == pid || _isInteractiveShell(foreground)) return null;
		return foreground;
	}

	/// La shell che sta usando il terminale: [pid] o una aperta al suo interno (es. `zsh` dentro `bash`).
	static int _innermostShell(int pid)
	{
		final foreground = _foregroundGroup(pid);
		return foreground != null && _isInteractiveShell(foreground) ? foreground : pid;
	}

	/// Gruppo di processi in primo piano nel terminale di [pid] (campo `tpgid` di `/proc/<pid>/stat`).
	static int? _foregroundGroup(int pid)
	{
		final stat = _read('/proc/$pid/stat');
		if (stat == null) return null;
		// Il nome del processo è tra parentesi e può contenere spazi: si parte dall'ultima.
		// Poi: stato, ppid, pgrp, session, tty, tpgid.
		final fields = stat.substring(stat.lastIndexOf(')') + 1).trim().split(' ');
		final group = fields.length > 5 ? int.tryParse(fields[5]) : null;
		return group == null || group <= 0 ? null : group;
	}

	/// True per una shell senza script da eseguire (`bash`, `zsh -l`; non `bash script.sh` o `sh -c ...`).
	static bool _isInteractiveShell(int pid)
	{
		final args = (_read('/proc/$pid/cmdline') ?? '').split('\x00')..removeWhere((a) => a.isEmpty);
		if (args.isEmpty) return false;
		final name = args.first.split('/').last.replaceFirst(RegExp('^-'), '');
		return _unixShells.contains(name) && args.skip(1).every((a) => a.startsWith('-') && a != '-c');
	}

	static String? _read(String path)
	{
		try
		{
			return File(path).readAsStringSync();
		}
		on FileSystemException
		{
			return null;
		}
	}

	static String? _linkTarget(String path)
	{
		try
		{
			return Link(path).targetSync();
		}
		on FileSystemException
		{
			return null;
		}
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- WINDOWS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	static const _snapProcess = 0x00000002;
	static const _invalidHandle = -1;

	static List<_ProcessInfo> _snapshot()
	{
		final api = _Kernel32.instance;
		final handle = api.createSnapshot(_snapProcess, 0);
		if (handle == _invalidHandle || handle == 0) return const [];

		final entry = calloc<_ProcessEntry>();
		final result = <_ProcessInfo>[];
		try
		{
			entry.ref.dwSize = sizeOf<_ProcessEntry>();
			var ok = api.first(handle, entry) != 0;
			while (ok)
			{
				result.add(_ProcessInfo(entry.ref.th32ProcessID, entry.ref.th32ParentProcessID, _readName(entry.ref.szExeFile)));
				ok = api.next(handle, entry) != 0;
			}
		}
		finally
		{
			calloc.free(entry);
			api.close(handle);
		}
		return result;
	}

	static String _readName(Array<Uint16> chars)
	{
		final codes = <int>[];
		for (var i = 0; i < 260; i++)
		{
			final c = chars[i];
			if (c == 0) break;
			codes.add(c);
		}
		return String.fromCharCodes(codes);
	}
}

class _ProcessInfo
{
	final int pid;
	final int parentPid;
	final String name;

	const _ProcessInfo(this.pid, this.parentPid, this.name);
}

/// PROCESSENTRY32W di Windows.
final class _ProcessEntry extends Struct
{
	@Uint32()
	external int dwSize;
	@Uint32()
	external int cntUsage;
	@Uint32()
	external int th32ProcessID;
	@IntPtr()
	external int th32DefaultHeapID;
	@Uint32()
	external int th32ModuleID;
	@Uint32()
	external int cntThreads;
	@Uint32()
	external int th32ParentProcessID;
	@Int32()
	external int pcPriClassBase;
	@Uint32()
	external int dwFlags;
	@Array(260)
	external Array<Uint16> szExeFile;
}

/// Funzioni di kernel32 usate per elencare i processi.
class _Kernel32
{
	static final instance = _Kernel32._();

	final int Function(int flags, int pid) createSnapshot;
	final int Function(int handle, Pointer<_ProcessEntry> entry) first;
	final int Function(int handle, Pointer<_ProcessEntry> entry) next;
	final int Function(int handle) close;

	factory _Kernel32._()
	{
		final lib = DynamicLibrary.open('kernel32.dll');
		return _Kernel32._from(
			lib.lookupFunction<IntPtr Function(Uint32, Uint32), int Function(int, int)>('CreateToolhelp32Snapshot'),
			lib.lookupFunction<Int32 Function(IntPtr, Pointer<_ProcessEntry>), int Function(int, Pointer<_ProcessEntry>)>('Process32FirstW'),
			lib.lookupFunction<Int32 Function(IntPtr, Pointer<_ProcessEntry>), int Function(int, Pointer<_ProcessEntry>)>('Process32NextW'),
			lib.lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle'),
		);
	}

	_Kernel32._from(this.createSnapshot, this.first, this.next, this.close);
}
