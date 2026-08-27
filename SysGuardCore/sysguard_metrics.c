//
//  sysguard_metrics.c
//  SysGuardCore
//
//  Created by Anussha on 13/08/26.
//

#include "sysguard_metrics.h"
#include <sys/sysctl.h>
#include <mach/mach.h>
#include <string.h>
#include <stdio.h>
#include <unistd.h>

#define SYSGUARD_INVALID_SNAPSHOT ((sysguard_snapshot_t){0,0,0,false})

static uint64_t sysguard_total_memory(void){
    int64_t mem;
    size_t len = sizeof(mem);
    if(sysctlbyname("hw.memsize",&mem,&len,NULL,0) != 0){
        return 0;
    }
    return (uint64_t)mem;
}


static uint64_t sysguard_used_memory(void){
    vm_size_t page_size;
    mach_port_t host_port = mach_host_self();
    host_page_size(host_port,&page_size);
    
    vm_statistics64_data_t vm_stats;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    if (host_statistics64(host_port, HOST_VM_INFO64,
                         (host_info64_t)&vm_stats, &count) != KERN_SUCCESS) {
            return 0;
        }

    uint64_t used_pages = vm_stats.active_count + vm_stats.wire_count;
    return used_pages * (uint64_t)page_size;
}



static bool sysguard_read_cpu_ticks(unsigned long long *idle, unsigned long long *total) {
    host_cpu_load_info_data_t load;
    mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;

    kern_return_t kr = host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO,
                                        (host_info_t)&load, &count);
    if (kr != KERN_SUCCESS) {
        return false;
    }

    unsigned long long user = load.cpu_ticks[CPU_STATE_USER];
    unsigned long long sys  = load.cpu_ticks[CPU_STATE_SYSTEM];
    unsigned long long idl  = load.cpu_ticks[CPU_STATE_IDLE];
    unsigned long long nice = load.cpu_ticks[CPU_STATE_NICE];

    *idle = idl;
    *total = user + sys + idl + nice;
    return true;
}

double sysguard_cpu_usage_percent(unsigned int interval_ms) {
    unsigned long long idle1, total1, idle2, total2;

    if (!sysguard_read_cpu_ticks(&idle1, &total1)) {
        return -1.0;
    }

    usleep(interval_ms * 1000);

    if (!sysguard_read_cpu_ticks(&idle2, &total2)) {
        return -1.0;
    }

    unsigned long long idle_delta = idle2 - idle1;
    unsigned long long total_delta = total2 - total1;

    if (total_delta == 0) {
        return 0.0;
    }

    return 100.0 * (1.0 - ((double)idle_delta / (double)total_delta));
}

sysguard_snapshot_t sysguard_take_snapshot(void) {
    uint64_t total = sysguard_total_memory();
    if (total == 0) {
        return SYSGUARD_INVALID_SNAPSHOT;
    }

    uint64_t used = sysguard_used_memory();
    double cpu = sysguard_cpu_usage_percent(200);  // 200ms sample window

    return (sysguard_snapshot_t){
        .cpu_usage_percent = cpu,
        .memory_used_bytes = used,
        .memory_total_bytes = total,
        .valid = true
    };
}
