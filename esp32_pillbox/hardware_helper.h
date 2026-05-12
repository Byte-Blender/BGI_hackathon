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

// ========================================
// Medication Reminder Timer
// ========================================
class MedicationReminder {
private:
  int hour;
  int minute;
  bool alerted;
  const int CHECK_INTERVAL = 60000;  // Check every minute
  unsigned long lastCheck;

public:
  MedicationReminder(int h, int m) : hour(h), minute(m), alerted(false), lastCheck(0) {}

  // Check if it's time for medication
  bool isTimeForMedication() {
    if (millis() - lastCheck < CHECK_INTERVAL) {
      return false;
    }
    lastCheck = millis();

    // Get current time (requires NTP sync)
    time_t now = time(nullptr);
    struct tm* timeinfo = localtime(&now);

    if (timeinfo->tm_hour == hour && timeinfo->tm_min == minute) {
      if (!alerted) {
        alerted = true;
        return true;
      }
    } else if (timeinfo->tm_min != minute) {
      alerted = false;
    }

    return false;
  }

  int getHour() { return hour; }
  int getMinute() { return minute; }
};

// ========================================
// EXAMPLE USAGE IN MAIN SKETCH
// ========================================

/*
// In global scope:
CompartmentSensor compartment1(32, 1, 1);  // Pin 32, Medicine ID 1, Compartment 1
Button confirmButton(12);
AlertSystem alerts(13, 2);  // Buzzer on pin 13, LED on pin 2

// In setup():
void setup() {
  // ... existing code ...
  alerts.beepPattern(2);  // Welcome beep
}

// In loop():
void loop() {
  // Check compartment sensors
  if (compartment1.wasOpened()) {
    Serial.println("💊 Compartment 1 opened!");
    alerts.beepPattern(3);
    alerts.blink(2);
  }

  // Check confirm button
  if (confirmButton.wasPressed()) {
    Serial.println("✓ Confirm button pressed!");
    alerts.beep(200);
    handleMedicineDispensed(1, 1);
  }

  // Check medication time
  // ... existing code ...
}
*/

#endif // HARDWARE_HELPER_H
