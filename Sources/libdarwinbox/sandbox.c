#include "darwinbox_sandbox.h"

#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

typedef struct {
    char *data;
    size_t length;
    size_t capacity;
} db_string_builder_t;

static int db_builder_reserve(db_string_builder_t *builder, size_t additional_length) {
    size_t required = builder->length + additional_length + 1;
    size_t next_capacity = builder->capacity == 0 ? 256 : builder->capacity;

    while (next_capacity < required) {
        next_capacity *= 2;
    }

    if (next_capacity == builder->capacity) {
        return 1;
    }

    char *next_data = realloc(builder->data, next_capacity);
    if (next_data == NULL) {
        return 0;
    }

    builder->data = next_data;
    builder->capacity = next_capacity;
    return 1;
}

static int db_builder_append_bytes(db_string_builder_t *builder, const char *bytes, size_t length) {
    if (!db_builder_reserve(builder, length)) {
        return 0;
    }

    memcpy(builder->data + builder->length, bytes, length);
    builder->length += length;
    builder->data[builder->length] = '\0';
    return 1;
}

static int db_builder_append_literal(db_string_builder_t *builder, const char *literal) {
    return db_builder_append_bytes(builder, literal, strlen(literal));
}

static int db_builder_append_escaped(db_string_builder_t *builder, const char *value) {
    const unsigned char *cursor = (const unsigned char *)value;

    while (*cursor != '\0') {
        if (*cursor == '\\' || *cursor == '"') {
            if (!db_builder_append_bytes(builder, "\\", 1)) {
                return 0;
            }
        }

        if (!db_builder_append_bytes(builder, (const char *)cursor, 1)) {
            return 0;
        }

        cursor += 1;
    }

    return 1;
}

static int db_path_is_directory(const char *path) {
    struct stat info;

    if (stat(path, &info) != 0) {
        return 0;
    }

    return S_ISDIR(info.st_mode);
}

static int db_builder_append_path_rule(db_string_builder_t *builder,
                                       const char *operation,
                                       const char *path) {
    const char *path_type = db_path_is_directory(path) ? "subpath" : "literal";

    if (!db_builder_append_literal(builder, "(allow ")) {
        return 0;
    }

    if (!db_builder_append_literal(builder, operation)) {
        return 0;
    }

    if (!db_builder_append_literal(builder, "\n    (")) {
        return 0;
    }

    if (!db_builder_append_literal(builder, path_type)) {
        return 0;
    }

    if (!db_builder_append_literal(builder, " \"")) {
        return 0;
    }

    if (!db_builder_append_escaped(builder, path)) {
        return 0;
    }

    return db_builder_append_literal(builder, "\"))\n");
}

static int db_builder_append_path_section(db_string_builder_t *builder,
                                          const char *operation,
                                          const char *const *paths,
                                          size_t count) {
    size_t index = 0;

    for (index = 0; index < count; index += 1) {
        if (!db_builder_append_path_rule(builder, operation, paths[index])) {
            return 0;
        }
    }

    return 1;
}

char *db_sandbox_profile_render(const char *const *readable_paths,
                                size_t readable_count,
                                const char *const *writable_paths,
                                size_t writable_count,
                                int allow_fork) {
    db_string_builder_t builder = {0};

    /* The sandboxed child still needs permission to exec the target binary. */
    if (!db_builder_append_literal(&builder, "(version 1)\n(deny default)\n\n(allow process-exec)\n\n")) {
        free(builder.data);
        return NULL;
    }

    if (!db_builder_append_path_section(&builder, "file-read*", readable_paths, readable_count)) {
        free(builder.data);
        return NULL;
    }

    if (readable_count > 0 && writable_count > 0) {
        if (!db_builder_append_literal(&builder, "\n")) {
            free(builder.data);
            return NULL;
        }
    }

    if (!db_builder_append_path_section(&builder, "file-write*", writable_paths, writable_count)) {
        free(builder.data);
        return NULL;
    }

    if (allow_fork) {
        if (builder.length > 0 && builder.data[builder.length - 1] != '\n') {
            if (!db_builder_append_literal(&builder, "\n")) {
                free(builder.data);
                return NULL;
            }
        }

        if (!db_builder_append_literal(&builder, "\n(allow process-fork)\n")) {
            free(builder.data);
            return NULL;
        }
    }

    return builder.data;
}

void db_sandbox_profile_free(char *profile) {
    free(profile);
}
