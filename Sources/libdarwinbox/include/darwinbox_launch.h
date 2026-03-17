#ifndef DARWINBOX_LAUNCH_H
#define DARWINBOX_LAUNCH_H

typedef struct {
    int did_exit;
    int exit_status;
    int was_signaled;
    int terminating_signal;
} db_launch_result_t;

int db_launch(const char *binary_path,
              const char *const *argv,
              const char *sandbox_profile,
              db_launch_result_t *result,
              char **error_message);

void db_launch_error_free(char *error_message);

#endif
