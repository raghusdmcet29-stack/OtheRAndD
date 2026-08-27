//
//  SysGuardSnapshot.hpp
//  SysGuardCore
//
//  Created by Anussha on 13/08/26.
//

#ifndef SysGuardSnapshot_h
#define SysGuardSnapshot_h

#pragma once
#include <cstdint>

extern "C" {
    #include "sysguard_metrics.h"
}

namespace sysguard {

class Snapshot {
public:
    static Snapshot capture() {
        return Snapshot(sysguard_take_snapshot());
    }

    bool isValid() const { return raw_.valid; }
    double cpuUsagePercent() const { return raw_.cpu_usage_percent; }
    uint64_t memoryUsedBytes() const { return raw_.memory_used_bytes; }
    uint64_t memoryTotalBytes() const { return raw_.memory_total_bytes; }
    double memoryUsagePercent() const {
        return raw_.memory_total_bytes == 0 ? 0.0
            : 100.0 * static_cast<double>(raw_.memory_used_bytes) / static_cast<double>(raw_.memory_total_bytes);
    }

private:
    explicit Snapshot(sysguard_snapshot_t raw) : raw_(raw) {}
    sysguard_snapshot_t raw_;
};

} // namespace sysguard

#endif /* SysGuardSnapshot_h */
