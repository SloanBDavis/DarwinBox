#include "darwinbox_codesign.h"

#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <Security/CSCommon.h>
#include <Security/cssmerr.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static char *db_codesign_copy_c_string(const char *source) {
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

static char *db_codesign_copy_cf_string(CFStringRef value) {
    CFIndex length = 0;
    CFIndex maximum_size = 0;
    char *buffer = NULL;

    if (value == NULL) {
        return NULL;
    }

    length = CFStringGetLength(value);
    maximum_size = CFStringGetMaximumSizeForEncoding(length, kCFStringEncodingUTF8) + 1;
    buffer = malloc((size_t)maximum_size);
    if (buffer == NULL) {
        return NULL;
    }

    if (!CFStringGetCString(value, buffer, maximum_size, kCFStringEncodingUTF8)) {
        free(buffer);
        return NULL;
    }

    return buffer;
}

static char *db_codesign_copy_status_message(OSStatus status) {
    CFStringRef message = SecCopyErrorMessageString(status, NULL);
    char *copy = NULL;
    char fallback[64];

    if (message != NULL) {
        copy = db_codesign_copy_cf_string(message);
        CFRelease(message);
        if (copy != NULL) {
            return copy;
        }
    }

    snprintf(fallback, sizeof(fallback), "OSStatus %d", (int)status);
    return db_codesign_copy_c_string(fallback);
}

static int db_codesign_copy_dictionary_string(CFDictionaryRef information,
                                              CFStringRef key,
                                              char **destination) {
    CFTypeRef value = NULL;

    *destination = NULL;

    if (information == NULL) {
        return 1;
    }

    value = CFDictionaryGetValue(information, key);
    if (value == NULL) {
        return 1;
    }

    if (CFGetTypeID(value) != CFStringGetTypeID()) {
        return 1;
    }

    *destination = db_codesign_copy_cf_string((CFStringRef)value);
    if (*destination == NULL) {
        return 0;
    }

    return 1;
}

static void db_codesign_result_reset(db_codesign_result_t *result) {
    if (result == NULL) {
        return;
    }

    result->is_signed = 0;
    result->is_valid = 0;
    result->is_trusted = 0;
    result->signing_identifier = NULL;
    result->team_id = NULL;
    result->error_message = NULL;
}

int db_codesign_verify(const char *binary_path, db_codesign_result_t *result) {
    CFURLRef url = NULL;
    SecStaticCodeRef static_code = NULL;
    CFDictionaryRef information = NULL;
    OSStatus status = errSecSuccess;

    if (result == NULL || binary_path == NULL) {
        return -1;
    }

    db_codesign_result_reset(result);

    url = CFURLCreateFromFileSystemRepresentation(
        kCFAllocatorDefault,
        (const UInt8 *)binary_path,
        (CFIndex)strlen(binary_path),
        false
    );
    if (url == NULL) {
        result->error_message = db_codesign_copy_c_string("Failed to create a file URL for the binary path");
        return -1;
    }

    status = SecStaticCodeCreateWithPath(url, kSecCSDefaultFlags, &static_code);
    if (status != errSecSuccess) {
        result->error_message = db_codesign_copy_status_message(status);
        CFRelease(url);
        return -1;
    }

    status = SecCodeCopySigningInformation(static_code, kSecCSSigningInformation, &information);
    if (status != errSecSuccess) {
        result->error_message = db_codesign_copy_status_message(status);
        CFRelease(static_code);
        CFRelease(url);
        return -1;
    }

    if (!db_codesign_copy_dictionary_string(information, kSecCodeInfoIdentifier, &result->signing_identifier) ||
        !db_codesign_copy_dictionary_string(information, kSecCodeInfoTeamIdentifier, &result->team_id)) {
        result->error_message = db_codesign_copy_c_string("Failed to copy signing information from Security.framework");
        CFRelease(information);
        CFRelease(static_code);
        CFRelease(url);
        return -1;
    }

    if (result->signing_identifier == NULL) {
        result->error_message = db_codesign_copy_c_string("Binary is unsigned");
        CFRelease(information);
        CFRelease(static_code);
        CFRelease(url);
        return 0;
    }

    result->is_signed = 1;

    status = SecStaticCodeCheckValidity(static_code, kSecCSDefaultFlags, NULL);
    if (status == errSecSuccess) {
        result->is_valid = 1;
        result->is_trusted = 1;
    } else if (status == CSSMERR_TP_NOT_TRUSTED) {
        /*
         * Distinguish trust policy from on-disk integrity. DarwinBox uses signing
         * primarily as a pre-launch identity and tamper check, so a valid signature
         * can still be useful even when the local machine does not trust the anchor.
         */
        result->is_valid = 1;
        result->is_trusted = 0;
        result->error_message = db_codesign_copy_c_string(
            "Signature is intact, but the signer is not trusted by the current system policy"
        );
    } else {
        result->error_message = db_codesign_copy_status_message(status);
        CFRelease(information);
        CFRelease(static_code);
        CFRelease(url);
        return 0;
    }

    CFRelease(information);
    CFRelease(static_code);
    CFRelease(url);
    return 0;
}

void db_codesign_result_free(db_codesign_result_t *result) {
    if (result == NULL) {
        return;
    }

    free(result->signing_identifier);
    free(result->team_id);
    free(result->error_message);
    db_codesign_result_reset(result);
}
