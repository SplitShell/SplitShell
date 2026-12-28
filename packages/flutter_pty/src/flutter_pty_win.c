#include <stdio.h>
#include <Windows.h>

#include "flutter_pty.h"

#include "include/dart_api.h"
#include "include/dart_api_dl.h"
#include "include/dart_native_api.h"

// --- SplitShell patch -------------------------------------------------------
// The original helpers had three bugs on Windows:
//  1. the executable was written twice (once as `executable`, once as argv[0]);
//  2. arguments were joined with spaces and never quoted, so paths with spaces broke;
//  3. UTF-8 bytes were cast one by one to WCHAR, breaking non-ASCII text.
// These versions convert UTF-8 -> UTF-16 properly and quote arguments following
// the rules used by CommandLineToArgvW / the MSVC runtime.

static int utf8_to_wide_length(const char *text)
{
    return MultiByteToWideChar(CP_UTF8, 0, text, -1, NULL, 0) - 1;
}

static int utf8_to_wide(const char *text, LPWSTR out, int capacity)
{
    return MultiByteToWideChar(CP_UTF8, 0, text, -1, out, capacity) - 1;
}

// Appends one argument to `out` (if not NULL), quoted when needed.
// Returns the number of WCHARs written (or needed).
static int append_quoted_arg(LPWSTR out, const char *arg)
{
    int length = utf8_to_wide_length(arg);
    LPWSTR wide = malloc((length + 1) * sizeof(WCHAR));
    if (wide == NULL) return 0;
    utf8_to_wide(arg, wide, length + 1);

    BOOL needs_quotes = length == 0;
    for (int i = 0; i < length && !needs_quotes; i++)
    {
        if (wide[i] == L' ' || wide[i] == L'\t' || wide[i] == L'"') needs_quotes = TRUE;
    }

    int n = 0;
    if (!needs_quotes)
    {
        for (int i = 0; i < length; i++)
        {
            if (out != NULL) out[n] = wide[i];
            n++;
        }
        free(wide);
        return n;
    }

    if (out != NULL) out[n] = L'"';
    n++;

    for (int i = 0; i < length; i++)
    {
        int backslashes = 0;
        while (i < length && wide[i] == L'\\')
        {
            backslashes++;
            i++;
        }

        if (i == length)
        {
            // Backslashes before the closing quote must be doubled.
            for (int b = 0; b < backslashes * 2; b++)
            {
                if (out != NULL) out[n] = L'\\';
                n++;
            }
            break;
        }

        if (wide[i] == L'"')
        {
            // Backslashes before a quote are doubled, then the quote is escaped.
            for (int b = 0; b < backslashes * 2 + 1; b++)
            {
                if (out != NULL) out[n] = L'\\';
                n++;
            }
        }
        else
        {
            for (int b = 0; b < backslashes; b++)
            {
                if (out != NULL) out[n] = L'\\';
                n++;
            }
        }

        if (out != NULL) out[n] = wide[i];
        n++;
    }

    if (out != NULL) out[n] = L'"';
    n++;

    free(wide);
    return n;
}

// Builds the command line from argv only. argv[0] is already the executable
// (see flutter_pty.dart), so `executable` is not written again.
static LPWSTR build_command(char *executable, char **arguments)
{
    if (arguments == NULL || arguments[0] == NULL)
    {
        if (executable == NULL) return NULL;
        char *fallback[] = {executable, NULL};
        return build_command(NULL, fallback);
    }

    int length = 0;
    for (int i = 0; arguments[i] != NULL; i++)
    {
        if (i > 0) length++;
        length += append_quoted_arg(NULL, arguments[i]);
    }

    LPWSTR command = malloc((length + 1) * sizeof(WCHAR));
    if (command == NULL) return NULL;

    int n = 0;
    for (int i = 0; arguments[i] != NULL; i++)
    {
        if (i > 0) command[n++] = L' ';
        n += append_quoted_arg(command + n, arguments[i]);
    }
    command[n] = 0;

    return command;
}

// Environment block: "KEY=VALUE\0KEY=VALUE\0\0" in UTF-16.
static LPWSTR build_environment(char **environment)
{
    int length = 0;
    if (environment != NULL)
    {
        for (int i = 0; environment[i] != NULL; i++) length += utf8_to_wide_length(environment[i]) + 1;
    }

    LPWSTR block = malloc((length + 1) * sizeof(WCHAR));
    if (block == NULL) return NULL;

    int n = 0;
    if (environment != NULL)
    {
        for (int i = 0; environment[i] != NULL; i++)
        {
            int written = utf8_to_wide(environment[i], block + n, length + 1 - n);
            n += written;
            block[n++] = 0;
        }
    }
    block[n] = 0;

    return block;
}

static LPWSTR build_working_directory(char *working_directory)
{
    if (working_directory == NULL) return NULL;

    int length = utf8_to_wide_length(working_directory);
    LPWSTR block = malloc((length + 1) * sizeof(WCHAR));
    if (block == NULL) return NULL;

    utf8_to_wide(working_directory, block, length + 1);
    return block;
}
// --- end SplitShell patch ---------------------------------------------------

typedef struct ReadLoopOptions
{
    HANDLE fd;

    Dart_Port port;

    HANDLE hMutex;

    BOOL ackRead;

} ReadLoopOptions;

static DWORD WINAPI read_loop(LPVOID arg)
{
    ReadLoopOptions *options = (ReadLoopOptions *)arg;

    char buffer[1024];

    while (1)
    {
        DWORD readlen = 0;

        if (options->ackRead)
        {
            WaitForSingleObject(options->hMutex, INFINITE);
        }

        BOOL ok = ReadFile(options->fd, buffer, sizeof(buffer), &readlen, NULL);

        if (!ok)
        {
            break;
        }

        if (readlen <= 0)
        {
            break;
        }

        Dart_CObject result;
        result.type = Dart_CObject_kTypedData;
        result.value.as_typed_data.type = Dart_TypedData_kUint8;
        result.value.as_typed_data.length = readlen;
        result.value.as_typed_data.values = (uint8_t *)buffer;

        Dart_PostCObject_DL(options->port, &result);
    }

    // SplitShell patch: this thread is the only user of the pipe.
    CloseHandle(options->fd);
    free(options);

    return 0;
}

static void start_read_thread(HANDLE fd, Dart_Port port, HANDLE mutex, BOOL ackRead)
{
    ReadLoopOptions *options = malloc(sizeof(ReadLoopOptions));

    options->fd = fd;
    options->port = port;
    options->hMutex = mutex;
    options->ackRead = ackRead;

    DWORD thread_id;

    HANDLE thread = CreateThread(NULL, 0, read_loop, options, 0, &thread_id);

    if (thread == NULL)
    {
        free(options);
    }
}

typedef struct WaitExitOptions
{
    HANDLE pid;

    Dart_Port port;

    HANDLE hMutex;
} WaitExitOptions;

static DWORD WINAPI wait_exit_thread(LPVOID arg)
{
    WaitExitOptions *options = (WaitExitOptions *)arg;

    DWORD exit_code = 0;

    WaitForSingleObject(options->pid, INFINITE);

    GetExitCodeProcess(options->pid, &exit_code);

    CloseHandle(options->pid);
    CloseHandle(options->hMutex);

    Dart_PostInteger_DL(options->port, exit_code);

    free(options);

    return 0;
}

static void start_wait_exit_thread(HANDLE pid, Dart_Port port, HANDLE mutex)
{
    WaitExitOptions *options = malloc(sizeof(WaitExitOptions));

    options->pid = pid;
    options->port = port;
    options->hMutex = mutex;

    DWORD thread_id;

    HANDLE thread = CreateThread(NULL, 0, wait_exit_thread, options, 0, &thread_id);

    if (thread == NULL)
    {
        free(options);
    }
}

typedef struct PtyHandle
{
    PHANDLE inputWriteSide;

    PHANDLE outputReadSide;

    HPCON hPty;

    DWORD dwProcessId;

    BOOL ackRead;

    HANDLE hMutex;

} PtyHandle;

char *error_message = NULL;

FFI_PLUGIN_EXPORT PtyHandle *pty_create(PtyOptions *options)
{
    HANDLE inputReadSide = NULL;
    HANDLE inputWriteSide = NULL;

    HANDLE outputReadSide = NULL;
    HANDLE outputWriteSide = NULL;

    if (!CreatePipe(&inputReadSide, &inputWriteSide, NULL, 0))
    {
        error_message = "Failed to create input pipe";
        return NULL;
    }

    if (!CreatePipe(&outputReadSide, &outputWriteSide, NULL, 0))
    {
        error_message = "Failed to create output pipe";
        return NULL;
    }

    COORD size;

    size.X = options->cols;
    size.Y = options->rows;

    HPCON hPty;

    HRESULT result = CreatePseudoConsole(size, inputReadSide, outputWriteSide, 0, &hPty);

    if (FAILED(result))
    {
        error_message = "Failed to create pseudo console";
        return NULL;
    }

    STARTUPINFOEX startupInfo;

    ZeroMemory(&startupInfo, sizeof(startupInfo));
    startupInfo.StartupInfo.cb = sizeof(startupInfo);

    startupInfo.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
    startupInfo.StartupInfo.hStdInput = NULL;
    startupInfo.StartupInfo.hStdOutput = NULL;
    startupInfo.StartupInfo.hStdError = NULL;

    SIZE_T bytesRequired;
    InitializeProcThreadAttributeList(NULL, 1, 0, &bytesRequired);
    startupInfo.lpAttributeList = (PPROC_THREAD_ATTRIBUTE_LIST)malloc(bytesRequired);

    BOOL ok = InitializeProcThreadAttributeList(startupInfo.lpAttributeList, 1, 0, &bytesRequired);

    if (!ok)
    {
        error_message = "Failed to initialize proc thread attribute list";
        return NULL;
    }

    ok = UpdateProcThreadAttribute(startupInfo.lpAttributeList,
                                   0,
                                   PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE,
                                   hPty,
                                   sizeof(hPty),
                                   NULL,
                                   NULL);

    if (!ok)
    {
        error_message = "Failed to update proc thread attribute list";
        return NULL;
    }

    LPWSTR command = build_command(options->executable, options->arguments);

    LPWSTR environment_block = build_environment(options->environment);

    LPWSTR working_directory = build_working_directory(options->working_directory);

    PROCESS_INFORMATION processInfo;
    ZeroMemory(&processInfo, sizeof(processInfo));

    // SplitShell patch: removed Sleep(1000), it blocked the UI thread for each new terminal.

    ok = CreateProcessW(NULL,
                        command,
                        NULL,
                        NULL,
                        FALSE,
                        EXTENDED_STARTUPINFO_PRESENT | CREATE_UNICODE_ENVIRONMENT,
                        environment_block,
                        working_directory,
                        &startupInfo.StartupInfo,
                        &processInfo);

    if (command != NULL)
    {
        free(command);
    }

    if (environment_block != NULL)
    {
        free(environment_block);
    }

    if (working_directory != NULL)
    {
        free(working_directory);
    }

    if (!ok)
    {
        error_message = "Failed to create process";
        DWORD error = GetLastError();
        printf("error no: %d\n", error);
        return NULL;
    }

    // SplitShell patch: these were never released. The pseudo console has its own
    // copy of its pipe ends; keeping ours open, the read thread would never end.
    DeleteProcThreadAttributeList(startupInfo.lpAttributeList);
    free(startupInfo.lpAttributeList);
    CloseHandle(processInfo.hThread);
    CloseHandle(inputReadSide);
    CloseHandle(outputWriteSide);

    HANDLE mutex = CreateSemaphore(
        NULL, // default security attributes
        1,    // initial count
        1,    // maximum count
        NULL);

    start_read_thread(outputReadSide, options->stdout_port, mutex, options->ackRead);

    start_wait_exit_thread(processInfo.hProcess, options->exit_port, mutex);

    PtyHandle *pty = malloc(sizeof(PtyHandle));

    if (pty == NULL)
    {
        error_message = "Failed to allocate pty handle";
        return NULL;
    }

    pty->inputWriteSide = inputWriteSide;
    pty->outputReadSide = outputReadSide;
    pty->hPty = hPty;
    pty->dwProcessId = processInfo.dwProcessId;
    pty->ackRead = options->ackRead;
    pty->hMutex = mutex;

    return pty;
}

static DWORD WINAPI close_console_thread(LPVOID arg)
{
    ClosePseudoConsole((HPCON)arg);
    return 0;
}

// SplitShell patch: releases a pty whose process has ended. Without it each closed
// terminal left a conhost.exe running until the app was closed.
// Must be called on the thread that uses [handle], which is not valid anymore after.
FFI_PLUGIN_EXPORT void pty_close(PtyHandle *handle)
{
    CloseHandle(handle->inputWriteSide);

    // On older versions of Windows it waits for the last output to be read.
    HANDLE thread = CreateThread(NULL, 0, close_console_thread, handle->hPty, 0, NULL);

    if (thread != NULL)
    {
        CloseHandle(thread);
    }

    free(handle);
}

FFI_PLUGIN_EXPORT void pty_write(PtyHandle *handle, char *buffer, int length)
{
    DWORD bytesWritten;

    WriteFile(handle->inputWriteSide, buffer, length, &bytesWritten, NULL);

    FlushFileBuffers(handle->inputWriteSide);

    return;
}

FFI_PLUGIN_EXPORT void pty_ack_read(PtyHandle *handle)
{
    if (handle->ackRead)
    {
        ReleaseSemaphore(handle->hMutex, 1, NULL);
    }
}

FFI_PLUGIN_EXPORT int pty_resize(PtyHandle *handle, int rows, int cols)
{
    COORD size;

    size.X = cols;
    size.Y = rows;

    return ResizePseudoConsole(handle->hPty, size);
}

FFI_PLUGIN_EXPORT int pty_getpid(PtyHandle *handle)
{
    return (int)handle->dwProcessId;
}

FFI_PLUGIN_EXPORT char *pty_error()
{
    return error_message;
}
