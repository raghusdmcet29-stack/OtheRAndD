//
//  sysguard_metrics.h
//  SysGuardCore
//
//  Created by Anussha on 13/08/26.
//

#ifndef sysguard_metrics_h
#define sysguard_metrics_h

#include <stdint.h>
#include <stdbool.h>

typedef  struct{
    double cpu_usage_percent;
    uint64_t memory_used_bytes;
    uint64_t memory_total_bytes;
    bool valid;
} sysguard_snapshot_t;

// Takes a single snapshot of current system metrics.
// Returns a snapshot with valid=false if the underlying syscall fails.
sysguard_snapshot_t sysguard_take_snapshot(void);
// Computes CPU usage percent by sampling processor ticks twice,
// separated by interval_ms milliseconds. Blocks for that duration.
double sysguard_cpu_usage_percent(unsigned int interval_ms);

#endif /* sysguard_metrics_h */
