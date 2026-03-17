#include "darwinbox_launch.h"

#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

typedef struct {
    int stage;
    int errnum;
    char message[256];
} db_child_error_t;

enum {
    DB_CHILD_STAGE_EXEC = 1,
};

static char *db_copy_string(const char *source) {
    size_t length = 0;
    char *copy = NULL;

    if (source == NULL) {
        return NULL;
    }

    length = strlen(source) + 1;
    copy = malloc(length);
    if (copy == NULL) {
        return NULL;
    }

    memcpy(copy, source, length);
    return copy;
}

static int db_set_cloexec(int fd) {
    int flags = fcntl(fd, F_GETFD);

    if (flags == -1) {
        return 0;
    }

    return fcntl(fd, F_SETFD, flags | FD_CLOEXEC) != -1;
}

static void db_write_child_error(int fd, int stage, int errnum, const char *message) {
    db_child_error_t error = {0};
    ssize_t unused = 0;

    error.stage = stage;
    error.errnum = errnum;

    if (message != NULL) {
        snprintf(error.message, sizeof(error.message), "%s", message);
    }

    unused = write(fd, &error, sizeof(error));
    (void)unused;
}

static char *db_format_child_error(const db_child_error_t *error) {
    const char *stage = "Process execution failed";
    const char *detail = error->message;
    int length = 0;
    char *message = NULL;

    if (error->stage != DB_CHILD_STAGE_EXEC) {
        stage = "Child process failed";
    }

    if (detail[0] == '\0') {
        detail = error->errnum == 0 ? "Unknown error" : strerror(error->errnum);
    }

    length = snprintf(NULL, 0, "%s: %s", stage, detail);
    if (length < 0) {
        return NULL;
    }

    message = malloc((size_t)length + 1);
    if (message == NULL) {
        return NULL;
    }

    snprintf(message, (size_t)length + 1, "%s: %s", stage, detail);
    return message;
}

static int db_wait_for_child(pid_t pid, int *status) {
    while (waitpid(pid, status, 0) == -1) {
        if (errno != EINTR) {
            return -1;
        }
    }

    return 0;
}

static size_t db_count_arguments(const char *const *argv) {
    size_t count = 0;

    while (argv != NULL && argv[count] != NULL) {
        count += 1;
    }

    return count;
}

static char **db_build_sandbox_exec_argv(const char *sandbox_profile,
                                         const char *const *argv) {
    size_t original_count = db_count_arguments(argv);
    char **child_argv = calloc(original_count + 4, sizeof(char *));
    size_t index = 0;

    if (child_argv == NULL) {
        return NULL;
    }

    child_argv[0] = "/usr/bin/sandbox-exec";
    child_argv[1] = "-p";
    /* sandbox-exec expects the full profile text as the argument to -p. */
    child_argv[2] = (char *)sandbox_profile;

    for (index = 0; index < original_count; index += 1) {
        child_argv[index + 3] = (char *)argv[index];
    }

    child_argv[original_count + 3] = NULL;
    return child_argv;
}

int db_launch(const char *binary_path,
              const char *const *argv,
              const char *sandbox_profile,
              db_launch_result_t *result,
              char **error_message) {
    int error_pipe[2] = {-1, -1};
    pid_t pid = -1;
    int status = 0;
    ssize_t bytes_read = 0;
    db_child_error_t child_error = {0};
    char **child_argv = NULL;

    (void)binary_path;

    if (error_message != NULL) {
        *error_message = NULL;
    }

    if (result != NULL) {
        memset(result, 0, sizeof(*result));
    }

    child_argv = db_build_sandbox_exec_argv(sandbox_profile, argv);
    if (child_argv == NULL) {
        if (error_message != NULL) {
            *error_message = db_copy_string("Failed to prepare sandbox-exec arguments");
        }
        return -1;
    }

    if (pipe(error_pipe) != 0) {
        if (error_message != NULL) {
            *error_message = db_copy_string(strerror(errno));
        }
        free(child_argv);
        return -1;
    }

    if (!db_set_cloexec(error_pipe[1])) {
        if (error_message != NULL) {
            *error_message = db_copy_string(strerror(errno));
        }
        close(error_pipe[0]);
        close(error_pipe[1]);
        free(child_argv);
        return -1;
    }

    pid = fork();
    if (pid < 0) {
        if (error_message != NULL) {
            *error_message = db_copy_string(strerror(errno));
        }
        close(error_pipe[0]);
        close(error_pipe[1]);
        free(child_argv);
        return -1;
    }

    if (pid == 0) {
        close(error_pipe[0]);
        /* If exec succeeds, FD_CLOEXEC closes this pipe and the parent reads EOF. */
        execv("/usr/bin/sandbox-exec", child_argv);
        db_write_child_error(error_pipe[1], DB_CHILD_STAGE_EXEC, errno, strerror(errno));
        close(error_pipe[1]);
        _exit(127);
    }

    free(child_argv);
    close(error_pipe[1]);

    do {
        bytes_read = read(error_pipe[0], &child_error, sizeof(child_error));
    } while (bytes_read == -1 && errno == EINTR);

    close(error_pipe[0]);

    if (bytes_read > 0) {
        if (db_wait_for_child(pid, &status) != 0 && error_message != NULL && *error_message == NULL) {
            *error_message = db_copy_string(strerror(errno));
        }

        if (error_message != NULL && *error_message == NULL) {
            *error_message = db_format_child_error(&child_error);
        }

        return -1;
    }

    if (bytes_read == -1) {
        if (db_wait_for_child(pid, &status) != 0 && error_message != NULL && *error_message == NULL) {
            *error_message = db_copy_string(strerror(errno));
        }

        if (error_message != NULL && *error_message == NULL) {
            *error_message = db_copy_string(strerror(errno));
        }

        return -1;
    }

    if (db_wait_for_child(pid, &status) != 0) {
        if (error_message != NULL) {
            *error_message = db_copy_string(strerror(errno));
        }
        return -1;
    }

    if (result != NULL) {
        if (WIFEXITED(status)) {
            result->did_exit = 1;
            result->exit_status = WEXITSTATUS(status);
        } else if (WIFSIGNALED(status)) {
            result->was_signaled = 1;
            result->terminating_signal = WTERMSIG(status);
        }
    }

    return 0;
}

void db_launch_error_free(char *error_message) {
    free(error_message);
}
