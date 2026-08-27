//
//  main.cpp
//  testingcpp
//
//  Created by Anussha on 23/07/26.
//
#include <iostream>
#include <type_traits>

template <typename T>
void describe(T value) {
    if constexpr (std::is_integral<T>::value) {
        std::cout << "integral: " << value << "\n";
    } else {
        std::cout << "not integral\n";
    }
}

int main() {
    describe(42);
    describe(3.14);
    return 0;
}
