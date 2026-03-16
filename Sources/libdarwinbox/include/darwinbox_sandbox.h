#ifndef DARWINBOX_SANDBOX_H
#define DARWINBOX_SANDBOX_H

#include <stddef.h>

char *db_sandbox_profile_render(const char *const *readable_paths,
                                size_t readable_count,
                                const char *const *writable_paths,
                                size_t writable_count,
                                int allow_fork);

void db_sandbox_profile_free(char *profile);

#endif
