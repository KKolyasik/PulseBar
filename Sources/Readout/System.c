#include "Readout.h"
#include <mach/mach.h>
#include <net/if.h>
#include <net/if_dl.h>
#include <net/route.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/sysctl.h>

bool pb_cpu(PBTicks *result) {
    host_cpu_load_info_data_t load;
    mach_msg_type_number_t size = HOST_CPU_LOAD_INFO_COUNT;
    mach_port_t host = mach_host_self();
    kern_return_t status = host_statistics(host, HOST_CPU_LOAD_INFO, (host_info_t)&load, &size);
    mach_port_deallocate(mach_task_self(), host);
    if (status != KERN_SUCCESS || size != HOST_CPU_LOAD_INFO_COUNT) return false;
    *result = (PBTicks) {
        .user = load.cpu_ticks[CPU_STATE_USER], .system = load.cpu_ticks[CPU_STATE_SYSTEM],
        .nice = load.cpu_ticks[CPU_STATE_NICE], .idle = load.cpu_ticks[CPU_STATE_IDLE]
    };
    return true;
}

bool pb_memory(PBPages *result) {
    vm_statistics64_data_t info;
    mach_msg_type_number_t size = HOST_VM_INFO64_COUNT;
    mach_port_t host = mach_host_self();
    kern_return_t status = host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&info, &size);
    mach_port_deallocate(mach_task_self(), host);
    if (status != KERN_SUCCESS || size < HOST_VM_INFO64_REV1_COUNT) return false;
    *result = (PBPages) {
        .anonymous = info.internal_page_count, .purgeable = info.purgeable_count,
        .wired = info.wire_count, .compressed = info.compressor_page_count, .pageSize = vm_kernel_page_size
    };
    return true;
}

bool pb_swap(uint64_t *bytes) {
    struct xsw_usage usage;
    size_t size = sizeof(usage);
    if (sysctlbyname("vm.swapusage", &usage, &size, NULL, 0) != 0) return false;
    *bytes = usage.xsu_used;
    return true;
}

// Use 64-bit interface counters. Only count enN links, to avoid counting
// the same traffic a second time via tunnels, loopback and bridges.
int pb_network(PBTraffic *output, size_t capacity) {
    int mib[] = { CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0 };
    size_t size = 0;
    if (sysctl(mib, 6, NULL, &size, NULL, 0) || !size) return -1;
    char *buffer = malloc(size);
    if (!buffer) return -1;
    if (sysctl(mib, 6, buffer, &size, NULL, 0)) {
        free(buffer);
        return -1;
    }
    size_t count = 0;
    for (size_t offset = 0; offset + 4 <= size && count < capacity;) {
        const struct if_msghdr2 *msg = (const struct if_msghdr2 *)(buffer + offset);
        size_t length = msg->ifm_msglen;
        if (length < 4 || length > size - offset) break;
        offset += length;
        if (msg->ifm_type != RTM_IFINFO2 || length < sizeof(*msg)) continue;
        if (!(msg->ifm_flags & IFF_UP) || (msg->ifm_flags & IFF_LOOPBACK)) continue;
        if (length < sizeof(*msg) + offsetof(struct sockaddr_dl, sdl_data) + 3) continue;
        const struct sockaddr_dl *address = (const struct sockaddr_dl *)(msg + 1);
        if (address->sdl_family != AF_LINK || address->sdl_nlen < 3 ||
            memcmp(address->sdl_data, "en", 2) || address->sdl_data[2] < '0' || address->sdl_data[2] > '9') continue;
        output[count++] = (PBTraffic) {
            .index = msg->ifm_index,
            .received = msg->ifm_data.ifi_ibytes, .sent = msg->ifm_data.ifi_obytes
        };
    }
    free(buffer);
    return (int)count;
}
