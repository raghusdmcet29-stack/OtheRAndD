//
//  main.cpp
//  SysGuardEngineTest
//
//  Created by Anussha on 13/08/26.
//

#include <iostream>
#include "SysGuardEngine.cpp"  // temporary direct include, will clean up after this works

int main() {
    auto results = sysguard_engine_run_checks();

    for (const auto& r : results) {
        if (r.triggered) {
            std::cout << "ALERT: " << r.message << "\n";
        } else {
            std::cout << "OK\n";
        }
    }

    return 0;
}
