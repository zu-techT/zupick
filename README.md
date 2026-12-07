# zupick (`com.zu.pick`)

Flutter-based Android assistant for automatically accepting **Porter** (Swipe) and **Rapido** (Tap) orders based on customizable filters.

## Features
- **Porter Auto-Accept (Swipe Gesture)**: Automatically performs a left-to-right swipe gesture on the accept slider when an order matches your filters.
- **Rapido Auto-Accept (Tap Gesture)**: Automatically taps the Accept button when an order matches your filters.
- **Smart Filters**:
  - Minimum Fare (₹)
  - Maximum Pickup Distance (km)
  - Maximum Drop Distance (km)
  - Include Area / Keywords
  - Exclude Area / Keywords
- **Per-App & Master Toggles**: Enable/disable Porter and Rapido independently.
- **Live Activity Log**: View accepted/skipped order logs inside the app.

## Build & Run
```bash
flutter pub get
flutter build apk --release
```

## Setup on Android
1. Install the APK on your Android device.
2. Open **zupick** and tap **Enable Accessibility Service**.
3. Turn on **zupick** in Android Accessibility Settings.
4. Configure your filters and toggle **Master Auto-Accept** ON.
