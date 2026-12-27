#include "Readout.h"
#include <IOKit/IOKitLib.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

// AppleSMC user client selector 2. Only GetKeyInfo (9) and ReadBytes (5)
// are used. Keep the fixed ABI in C, independent of Swift struct layout.
typedef struct {
    uint32_t key;
    uint8_t version[6], padding[2], powerLimits[16];
    uint32_t size, type;
    uint8_t attributes, reserved[3];
    uint8_t result, status, operation;
    uint32_t argument;
    uint8_t payload[32];
} Message;
_Static_assert(sizeof(Message) == 80 && offsetof(Message, payload) == 48, "SMC ABI");

typedef struct { uint32_t key, size, type; } Descriptor;
struct PBSensors {
    io_connect_t connection;
    size_t count;
    Descriptor keys[96];
};

PBSensors *pb_open(void) {
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!service) return NULL;
    io_connect_t connection = MACH_PORT_NULL;
    kern_return_t status = IOServiceOpen(service, mach_task_self(), 0, &connection);
    IOObjectRelease(service);
    if (status != KERN_SUCCESS) return NULL;
    PBSensors *sensors = calloc(1, sizeof(*sensors));
    if (!sensors) {
        IOServiceClose(connection);
        return NULL;
    }
    sensors->connection = connection;
    return sensors;
}

void pb_close(PBSensors *sensors) {
    if (!sensors) return;
    IOServiceClose(sensors->connection);
    free(sensors);
}

static bool request(PBSensors *sensors, Message *in, Message *out) {
    size_t length = sizeof(*out);
    memset(out, 0, length);
    kern_return_t status = IOConnectCallStructMethod(
        sensors->connection, 2, in, sizeof(*in), out, &length);
    return status == KERN_SUCCESS && length == sizeof(*out) && out->result == 0;
}

static uint32_t tag(const char *key) {
    const uint8_t *p = (const uint8_t *)key;
    return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3];
}

static Descriptor describe(PBSensors *sensors, uint32_t key) {
    for (size_t i = 0; i < sensors->count; ++i) {
        if (sensors->keys[i].key == key) return sensors->keys[i];
    }
    Message in = { .key = key, .operation = 9 }, out;
    Descriptor info = { .key = key };
    if (request(sensors, &in, &out) && out.size <= sizeof(out.payload)) {
        info.size = out.size;
        info.type = out.type;
    }
    // Cache missing keys too, until a wake or reconnect.
    if (sensors->count < sizeof(sensors->keys) / sizeof(*sensors->keys)) {
        sensors->keys[sensors->count++] = info;
    }
    return info;
}

double pb_read(PBSensors *sensors, const char *key) {
    if (!sensors || !key || strlen(key) != 4) return NAN;
    Descriptor d = describe(sensors, tag(key));
    if (!d.size) return NAN;
    Message in = { .key = d.key, .size = d.size, .type = d.type, .operation = 5 }, out;
    if (!request(sensors, &in, &out)) return NAN;
    if (d.size == 4 && d.type == tag("flt ")) {
        float value;
        memcpy(&value, out.payload, sizeof(value));
        return isfinite(value) ? value : NAN;
    }
    if (d.size == 1 && d.type == tag("ui8 ")) return out.payload[0];
    if (d.size == 2) {
        uint16_t value = (uint16_t)((out.payload[0] << 8) | out.payload[1]);
        if (d.type == tag("sp78")) return (int16_t)value / 256.0;
        if (d.type == tag("fpe2")) return value / 4.0;
        if (d.type == tag("ui16")) return value;
    }
    return NAN;
}
