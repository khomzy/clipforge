#include "clipforge_c_api.h"
#include <cstring>
#include <cstdlib>

extern "C" {

const char* cf_engine_version() {
    const char* version = "ClipForge Engine 0.6.0";
    char* result = (char*)malloc(strlen(version) + 1);
    strcpy(result, version);
    return result;
}

void cf_free_string(char* ptr) {
    if (ptr != nullptr) free(ptr);
}

}
