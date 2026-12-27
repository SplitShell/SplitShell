
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <signal.h>

#include <pthread.h>
#include <unistd.h>
#include <termios.h>
#include <sys/ioctl.h>
#include <sys/wait.h>

#include "forkpty.h"
#include "flutter_pty.h"

#include "include/dart_api.h"
#include "include/dart_api_dl.h"
#include "include/dart_native_api.h"

typedef struct PtyHandle
{
    int ptm;

    int pid;

    pthread_mutex_t mutex;

    // SplitShell patch: guards ptm, closed by the read thread when the shell ends.
    pthread_mutex_t fdMutex;

    bool ackRead;

} PtyHandle;

typedef struct ReadLoopOptions
{
    int fd;

    PtyHandle *handle;

    pthread_mutex_t *mutex;

    Dart_Port port;

    bool waitForReadAck;

} ReadLoopOptions;

char *error_message = NULL;

static void *read_loop(void *arg)
{
    ReadLoopOptions *options = (ReadLoopOptions *)arg;

    char buffer[1024];

    while (1)
    {
        if (options->waitForReadAck)
        {
            // if we are in ack mode then we get a mutex here that is
            // freed again once the chunk of data has been processed
            pthread_mutex_lock(options->mutex);
        }
        ssize_t n = read(options->fd, buffer, sizeof(buffer));

        if (n < 0)
        {
            if (errno == EINTR)
            {
                continue;
            }
            break;
        }

        if (n == 0)
        {
            break;
        }

        Dart_CObject result;
        result.type = Dart_CObject_kTypedData;
        result.value.as_typed_data.type = Dart_TypedData_kUint8;
        result.value.as_typed_data.length = n;
        result.value.as_typed_data.values = (uint8_t *)buffer;

        Dart_PostCObject_DL(options->port, &result);
    }

    // SplitShell patch: the shell is gone, release the master.
    pthread_mutex_lock(&options->handle->fdMutex);
    close(options->handle->ptm);
    options->handle->ptm = -1;
    pthread_mutex_unlock(&options->handle->fdMutex);
    free(options);

    return NULL;
}

static void start_read_thread(PtyHandle *handle, Dart_Port port, pthread_mutex_t *mutex, bool waitForReadAck)
{
    ReadLoopOptions *options = malloc(sizeof(ReadLoopOptions));

    options->fd = handle->ptm;

    options->handle = handle;

    options->port = port;

    options->mutex = mutex;

    options->waitForReadAck = waitForReadAck;

    pthread_t _thread;

    pthread_create(&_thread, NULL, &read_loop, options);
    pthread_detach(_thread);
}

typedef struct WaitExitOptions
{
    int pid;

    Dart_Port port;

} WaitExitOptions;

static void *wait_exit_thread(void *arg)
{
    WaitExitOptions *options = (WaitExitOptions *)arg;

    // SplitShell patch: once the app has used Process.run/start, Dart waits for every
    // child and can take this exit status first: waitpid then fails with ECHILD.
    int status = 0;

    while (waitpid(options->pid, &status, 0) < 0)
    {
        if (errno != EINTR)
        {
            status = 0;
            break;
        }
    }

    if (WIFEXITED(status))
    {
        Dart_PostInteger_DL(options->port, WEXITSTATUS(status));
    }
    else if (WIFSIGNALED(status))
    {
        Dart_PostInteger_DL(options->port, -WTERMSIG(status));
    }

    free(options);

    return NULL;
}

static void start_wait_exit_thread(int pid, Dart_Port port)
{
    WaitExitOptions *options = malloc(sizeof(WaitExitOptions));

    options->pid = pid;

    options->port = port;

    pthread_t _thread;

    pthread_create(&_thread, NULL, &wait_exit_thread, options);
    pthread_detach(_thread);
}

static void set_environment(char **environment)
{
    if (environment == NULL)
    {
        return;
    }

    while (*environment != NULL)
    {
        putenv(*environment);
        environment++;
    }
}

// SplitShell patch: Dart ignores some signals (SIGPIPE) and blocks others. Both survive
// exec, so without this the commands in the shell would behave differently.
static void reset_signals(void)
{
    for (int sig = 1; sig < NSIG; sig++)
    {
        signal(sig, SIG_DFL);
    }

    sigset_t none;
    sigemptyset(&none);
    sigprocmask(SIG_SETMASK, &none, NULL);
}

FFI_PLUGIN_EXPORT PtyHandle *pty_create(PtyOptions *options)
{
    struct winsize ws;
    memset(&ws, 0, sizeof(ws));

    ws.ws_row = options->rows;
    ws.ws_col = options->cols;

    int ptm;

    int pid = pty_forkpty(&ptm, NULL, NULL, &ws);

    if (pid < 0)
    {
        error_message = "pty_forkpty failed";
        perror("pty_forkpty");
        return NULL;
    }

    if (pid == 0)
    {
        reset_signals();
        set_environment(options->environment);

        if (options->working_directory != NULL && strlen(options->working_directory) > 0)
        {
            chdir(options->working_directory);
        }

        int ok = execvp(options->executable, options->arguments);

        if (ok < 0)
        {
            perror(options->executable);
        }
        // SplitShell patch: without this the child would go on as a second copy of the app.
        _exit(127);
    }

    PtyHandle *handle = (PtyHandle *)malloc(sizeof(PtyHandle));

    handle->ptm = ptm;
    handle->pid = pid;
    pthread_mutex_init(&handle->mutex, NULL);
    pthread_mutex_init(&handle->fdMutex, NULL);
    handle->ackRead = options->ackRead;

    start_read_thread(handle, options->stdout_port, &handle->mutex, options->ackRead);

    start_wait_exit_thread(pid, options->exit_port);

    return handle;
}

FFI_PLUGIN_EXPORT void pty_write(PtyHandle *handle, char *buffer, int length)
{
    // SplitShell patch: a single write() can be partial.
    pthread_mutex_lock(&handle->fdMutex);
    while (handle->ptm >= 0 && length > 0)
    {
        ssize_t n = write(handle->ptm, buffer, length);
        if (n < 0)
        {
            if (errno == EINTR)
            {
                continue;
            }
            break;
        }
        buffer += n;
        length -= (int)n;
    }
    pthread_mutex_unlock(&handle->fdMutex);
}

FFI_PLUGIN_EXPORT void pty_ack_read(PtyHandle *handle)
{
    if (handle->ackRead)
    {
        // frees the mutex so that the next chunk of data can be read
        pthread_mutex_unlock(&handle->mutex);
    }
}

FFI_PLUGIN_EXPORT int pty_resize(PtyHandle *handle, int rows, int cols)
{
    struct winsize ws;
    memset(&ws, 0, sizeof(ws));

    ws.ws_row = rows;
    ws.ws_col = cols;

    pthread_mutex_lock(&handle->fdMutex);
    int result = handle->ptm >= 0 ? ioctl(handle->ptm, TIOCSWINSZ, &ws) : -1;
    pthread_mutex_unlock(&handle->fdMutex);
    return result;
}

FFI_PLUGIN_EXPORT int pty_getpid(PtyHandle *handle)
{
    return handle->pid;
}

FFI_PLUGIN_EXPORT char *pty_error(void)
{
    return NULL;
}
