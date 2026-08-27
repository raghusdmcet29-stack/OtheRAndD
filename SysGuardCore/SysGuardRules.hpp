//
//  SysGuardRules.hpp
//  SysGuardCore
//
//  Created by Anussha on 13/08/26.
//

#ifndef SysGuardRules_h
#define SysGuardRules_h
#pragma once
#include <variant>
#include <string>
#include "SysGuardSnapshot.hpp"

namespace sysguard {

struct CpuRule {
    double thresholdPercent;
};

struct MemoryRule {
    double thresholdPercent;
};

using Rule = std::variant<CpuRule, MemoryRule>;

struct AlertResult {
    bool triggered;
    std::string message;
};

// Function objects for std::visit — one overload per rule type.
// This IS the dispatch mechanism: no virtual, no base class.
struct RuleEvaluator {
    const Snapshot& snap;

    AlertResult operator()(const CpuRule& rule) const {
        if (snap.cpuUsagePercent() >= rule.thresholdPercent) {
            return { true, "CPU usage " + std::to_string(snap.cpuUsagePercent()) +
                            "% exceeds threshold " + std::to_string(rule.thresholdPercent) + "%" };
        }
        return { false, "" };
    }

    AlertResult operator()(const MemoryRule& rule) const {
        if (snap.memoryUsagePercent() >= rule.thresholdPercent) {
            return { true, "Memory usage " + std::to_string(snap.memoryUsagePercent()) +
                            "% exceeds threshold " + std::to_string(rule.thresholdPercent) + "%" };
        }
        return { false, "" };
    }
};

inline AlertResult evaluateRule(const Rule& rule, const Snapshot& snap) {
    return std::visit(RuleEvaluator{snap}, rule);
}

} // namespace sysguard

#endif /* SysGuardRules_h */
