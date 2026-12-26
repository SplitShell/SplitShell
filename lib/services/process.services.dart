import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Controlla se in una shell sta girando un comando (processi figli che non sono shell).
/// Solo Windows: altrove risponde sempre false.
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
