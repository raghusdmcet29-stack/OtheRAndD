//
//  main.c
//  SysGuardCoreTest
//
//  Created by Anussha on 13/08/26.
//

#include <stdio.h>
#include "sysguard_metrics.h"

int main(void) {
    sysguard_snapshot_t snap = sysguard_take_snapshot();

    if (!snap.valid) {
        printf("Snapshot invalid — sysctl call failed\n");
        return 1;
    }

    printf("CPU usage:    %.2f%%\n", snap.cpu_usage_percent);
    printf("Memory used:  %llu bytes (%.2f GB)\n",
           snap.memory_used_bytes,
           snap.memory_used_bytes / 1e9);
    printf("Memory total: %llu bytes (%.2f GB)\n",
           snap.memory_total_bytes,
           snap.memory_total_bytes / 1e9);

    return 0;
}
