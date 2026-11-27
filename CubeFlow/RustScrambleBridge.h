#pragma once
#include <stdint.h>

// Thread-safe. Returns UTF-8 on success, or NULL on invalid ID or failure.
// CubeFlow owns each returned string and must release it exactly once with
// cubeflow_scramble_free. Read only; never mutate it or pass it to free().
char * _Nullable cubeflow_scramble_generate(uint32_t puzzle);
void cubeflow_scramble_free(char * _Nullable scramble);
