# 🧠 flutter_liveness_detection

**flutter_liveness_detection** is a powerful and easy-to-integrate Flutter plugin that enables **real-time liveness detection** using the device’s front camera.  
This plugin validates the presence of a live human being by detecting natural facial movements such as:

- 👁️ Eye Blinking
- 😄 Smiling
- 🔄 Head movement (left and right)

> Ideal for applications that require face-based identity verification, such as **KYC**, **biometric login**, or **attendance systems**.

---

[![pub package](https://img.shields.io/pub/v/flutter_liveness_detection.svg)](https://pub.dev/packages/flutter_liveness_detection)
![Pub Points](https://img.shields.io/pub/points/flutter_liveness_detection)
![Likes](https://img.shields.io/pub/likes/flutter_liveness_detection)
[![GitHub Repo](https://img.shields.io/badge/github-rahmanprofile%2Fflutter_liveness_detection-blue?logo=github)](https://github.com/rahmanprofile/flutter_liveness_detection)

---

## 🚀 Features

- ✅ Detects facial movements to confirm user presence
- 👁️ Eye blink detection
- 😄 Smile detection
- ↔️ Head movement detection (left & right)
- 🎥 Front camera feed access
- 🧠 Real-time detection using optimized performance
- 📱 Supports both **Android** and **iOS**
- 🛠️ Easy to integrate into any Flutter project
- 🔐 Ideal for security-focused use cases

---

## 🔧 Getting Started

### 📦 Installation

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  flutter_liveness_detection: ^0.0.4

```

---

## 📋 Permissions & Requirements

To use `flutter_liveness_detection`, ensure the following:

### ✅ Android Requirements:
- **Minimum SDK version:** `21`
- **Permissions Required:**
  Add these to your `AndroidManifest.xml` file:

```xml
<uses-permission android:name="android.permission.CAMERA"/>
```

---
## 🛠️ Quick Usage

To trigger liveness detection, just call the widget inside a button press:

```dart
/// Quick Example: Start Liveness Detection & Get Selfie
            ///
            /// 1. Ask user to perform expressions (blink, smile, etc.)
            /// 2. Open liveness screen
            /// 3. Get selfie file when verification succeeds
            ///
            /// Works in 3 lines inside onPressed().

            ElevatedButton(
              onPressed: () async {
                final FlutterLivenessDetection detector = FlutterLivenessDetection();

                // Required liveness actions
                final actions = [Expression.smile, Expression.eyeblink];

                // Start detection
                final XFile? selfie = await detector.start(
                  context: context,
                  expressions: actions,
                );

                // If verification passed
                if (selfie != null) {
                  setState(() => imageFile = File(selfie.path));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text("Verification successful!")));
                }
              },
              child: const Text("Verify Now"),
            ),



