/*
  ========================================
  Hardware Integration Helper
  ========================================
  
  Optional helper functions for:
  - Compartment sensors
  - Button input
  - Buzzer/LED alerts
  - Time-based reminders
  
  Include this file if using physical hardware
*/

#ifndef HARDWARE_HELPER_H
#define HARDWARE_HELPER_H

// ========================================
// Compartment Sensor Handler
// ========================================
class CompartmentSensor {
private:
  int pin;
  int medicineId;
  int compartmentNumber;
  bool lastState;
  unsigned long lastChangeTime;
  const unsigned long DEBOUNCE_TIME = 100;  // 100ms debounce

public:
  CompartmentSensor(int sensorPin, int id, int compartment) 
    : pin(sensorPin), medicineId(id), compartmentNumber(compartment), 
      lastState(LOW), lastChangeTime(0) {
    pinMode(pin, INPUT);
  }

  // Check if compartment was opened (debounced)
  bool wasOpened() {
    bool currentState = digitalRead(pin);
    
    if (currentState != lastState) {
      if (millis() - lastChangeTime > DEBOUNCE_TIME) {
        lastState = currentState;
        lastChangeTime = millis();
        
        // Rising edge = opened
        if (currentState == HIGH) {
          return true;
        }
      }
    }
    return false;
  }

  int getMedicineId() { return medicineId; }
  int getCompartmentNumber() { return compartmentNumber; }
};

// ========================================
// Button Handler
// ========================================
class Button {
private:
  int pin;
  bool lastState;
  unsigned long lastChangeTime;
  const unsigned long DEBOUNCE_TIME = 50;  // 50ms debounce

public:
  Button(int buttonPin) : pin(buttonPin), lastState(HIGH), lastChangeTime(0) {
    pinMode(pin, INPUT_PULLUP);
  }

  // Check if button was pressed (debounced)
  bool wasPressed() {
    bool currentState = digitalRead(pin);
    
    if (currentState != lastState) {
      if (millis() - lastChangeTime > DEBOUNCE_TIME) {
        lastState = currentState;
        lastChangeTime = millis();
        
        // Falling edge = pressed (active low)
        if (currentState == LOW) {
          return true;
        }
      }
    }
    return false;
  }

  // Check if button is currently held
  bool isHeld() {
    return digitalRead(pin) == LOW;
  }
};

