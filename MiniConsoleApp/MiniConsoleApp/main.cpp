//
//  main.cpp
//  MiniConsoleApp
//
//  Created by Anussha on 29/04/26.
//

#include <iostream>

using namespace std;

void showMenu() {
    cout << "\n===== MINI CONSOLE APP =====\n";
    cout << "1. Say Hello\n";
    cout << "2. Add Numbers\n";
    cout << "3. Multiply Numbers\n";
    cout << "4. Exit\n";
    cout << "Choose an option: ";
}

void sayHello() {
    cout << "Hello! Welcome to your mini console app 🚀\n";
}

void addNumbers() {
    int a, b;
    cout << "Enter two numbers: ";
    cin >> a >> b;
    cout << "Sum = " << (a + b) << endl;
}

void multiplyNumbers() {
    int a, b;
    cout << "Enter two numbers: ";
    cin >> a >> b;
    cout << "Product = " << (a * b) << endl;
}

int main() {
    int choice;

    do {
        showMenu();
        cin >> choice;

        switch (choice) {
            case 1:
                sayHello();
                break;
            case 2:
                addNumbers();
                break;
            case 3:
                multiplyNumbers();
                break;
            case 4:
                cout << "Exiting... Bye 👋\n";
                break;
            default:
                cout << "Invalid choice. Try again.\n";
        }

    } while (choice != 4);

    return 0;
}
