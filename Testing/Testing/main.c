//
//  main.c
//  Testing
//
//  Created by Anussha on 23/07/26.
#include <stdio.h>
#include <stdalign.h>

int main(void) {
    _Alignas(16) char buffer[16];
    printf("Alignment of buffer: %zu\n", _Alignof(typeof(buffer)));
    printf("Default alignment of int: %zu\n", _Alignof(int));
    return 0;
}
