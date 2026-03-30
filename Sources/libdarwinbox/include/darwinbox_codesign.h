#ifndef DARWINBOX_CODESIGN_H
#define DARWINBOX_CODESIGN_H

typedef struct {
    int is_signed;
    int is_valid;
    int is_trusted;
    char *signing_identifier;
    char *team_id;
    char *error_message;
} db_codesign_result_t;

int db_codesign_verify(const char *binary_path, db_codesign_result_t *result);

void db_codesign_result_free(db_codesign_result_t *result);

#endif
