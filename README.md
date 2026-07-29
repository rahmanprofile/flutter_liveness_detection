# 🛡️ flutter_liveness_detection

A free, open-source Flutter plugin for real-time face liveness detection using the device's front camera — built for biometric verification, KYC, and secure login flows.

<table>
  <tr>
    <td align="center">
      <img src="https://raw.githubusercontent.com/rahmanprofile/flutter_liveness_detection/main/assets/example_with_face_mask.png" width="250"/>
      <br/><b>With Face Mask</b>
    </td>
    <td align="center">
      <img src="https://raw.githubusercontent.com/rahmanprofile/flutter_liveness_detection/main/assets/example_without_face_mask.png" width="250"/>
      <br/><b>Without Face Mask</b>
    </td>
  </tr>
</table>

[![pub package](https://img.shields.io/pub/v/flutter_liveness_detection.svg)](https://pub.dev/packages/flutter_liveness_detection)
![Pub Points](https://img.shields.io/pub/points/flutter_liveness_detection)
![Likes](https://img.shields.io/pub/likes/flutter_liveness_detection)
[![GitHub Repo](https://img.shields.io/badge/github-rahmanprofile%2Fflutter_liveness_detection-blue?logo=github)](https://github.com/rahmanprofile/flutter_liveness_detection)

---

## Features

- **Real-time liveness detection** — confirms a live human, not a photo or video
- **Blink, smile, and head-turn checks** — verifies natural facial movement
- **Selfie capture** — returns a verified selfie on success
- **Cross-platform** — works on Android and iOS
- **Simple integration** — minimal setup, no paid API required

---

## Use Cases

- **KYC verification** — banking, fintech, and identity onboarding
- **Biometric login** — secure face-based authentication
- **Attendance systems** — office or school check-in
- **Account security** — preventing bot or spoofed sign-ups
- **Identity re-verification** — confirming a live user before sensitive actions (payments, password resets)

---

## Installation

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  flutter_liveness_detection: ^1.0.3
```