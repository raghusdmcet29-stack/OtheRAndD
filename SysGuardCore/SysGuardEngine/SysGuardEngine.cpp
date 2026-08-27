//
//  SysGuardEngine.cpp
//  SysGuardEngine
//
//  Created by Anussha on 13/08/26.
//
#include "SysGuardSnapshot.hpp"
#include "SysGuardRules.hpp"
#include <vector>
#include <iostream>

std::vector<sysguard::AlertResult> sysguard_engine_run_checks() {
    sysguard::Snapshot snap = sysguard::Snapshot::capture();

    std::vector<sysguard::Rule> rules = {
        sysguard::CpuRule{ 80.0 },
        sysguard::MemoryRule{ 90.0 }
    };

    std::vector<sysguard::AlertResult> results;
    for (const auto& rule : rules) {
        results.push_back(sysguard::evaluateRule(rule, snap));
    }
    return results;
}
