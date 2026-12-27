#pragma once

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct PBSensors PBSensors;
PBSensors *pb_open(void);
void pb_close(PBSensors *sensors);

// Invalid keys, types and unavailable sensors produce NaN. No write operations.
double pb_read(PBSensors *sensors, const char *key);

typedef struct {
    uint32_t user, system, nice, idle;
} PBTicks;
bool pb_cpu(PBTicks *result);

typedef struct {
    uint64_t anonymous, purgeable, wired, compressed, pageSize;
} PBPages;
bool pb_memory(PBPages *result);
bool pb_swap(uint64_t *bytes);

typedef struct {
    uint32_t index;
    uint64_t received, sent;
} PBTraffic;
int pb_network(PBTraffic *output, size_t capacity);
