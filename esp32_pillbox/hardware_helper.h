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

// ========================================
// Alert System (Buzzer/LED)
// ========================================
class AlertSystem {
private:
  int buzzerPin;
  int ledPin;
  bool buzzerEnabled;
  bool ledEnabled;

public:
  AlertSystem(int buzzer = -1, int led = -1) 
    : buzzerPin(buzzer), ledPin(led), buzzerEnabled(false), ledEnabled(false) {
    if (buzzerPin >= 0) {
      pinMode(buzzerPin, OUTPUT);
      digitalWrite(buzzerPin, LOW);
      buzzerEnabled = true;
    }
    if (ledPin >= 0) {
      pinMode(ledPin, OUTPUT);
      digitalWrite(ledPin, LOW);
      ledEnabled = true;
    }
  }

  // Single beep
  void beep(int duration = 200) {
    if (!buzzerEnabled) return;
    digitalWrite(buzzerPin, HIGH);
    delay(duration);
    digitalWrite(buzzerPin, LOW);
  }

  // Multiple beeps (alert pattern)
  void beepPattern(int count = 3, int duration = 100) {
    for (int i = 0; i < count; i++) {
      beep(duration);
      delay(100);
    }
  }

  // Continuous buzzer
  void startBuzzer() {
    if (!buzzerEnabled) return;
    digitalWrite(buzzerPin, HIGH);
  }

  void stopBuzzer() {
    if (!buzzerEnabled) return;
    digitalWrite(buzzerPin, LOW);
  }

  // LED control
  void ledOn() {
    if (!ledEnabled) return;
    digitalWrite(ledPin, HIGH);
  }

  void ledOff() {
    if (!ledEnabled) return;
    digitalWrite(ledPin, LOW);
  }

  // LED blink pattern
  void blink(int count = 3, int duration = 200) {
    if (!ledEnabled) return;
    for (int i = 0; i < count; i++) {
      digitalWrite(ledPin, HIGH);
      delay(duration);
      digitalWrite(ledPin, LOW);
      delay(duration);
    }
  }

  // Pulse effect
  void pulse(int count = 2) {
    if (!ledEnabled) return;
    for (int i = 0; i < count; i++) {
      for (int brightness = 0; brightness <= 255; brightness++) {
        analogWrite(ledPin, brightness);
        delay(5);
      }
      for (int brightness = 255; brightness >= 0; brightness--) {
        analogWrite(ledPin, brightness);
        delay(5);
      }
    }
  }
};

