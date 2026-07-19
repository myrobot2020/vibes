
# ☿ Ephemeris Dashboard - Android APK Build Package

## Files Included
- `ephemeris_app/main.py` - Kivy app with ephemeris engine
- `buildozer.spec` - Build configuration
- `requirements.txt` - Python dependencies

## How to Build APK

### Option 1: Using Buildozer (Linux/Mac/Termux)

```bash
# Install dependencies
pip install buildozer cython

# For Android, also need:
# sudo apt-get install -y git zip unzip openjdk-17-jdk python3-pip autoconf libtool pkg-config zlib1g-dev libncurses5-dev libncursesw5-dev libtinfo5 cmake libffi-dev libssl-dev

# Build APK
cd ephemeris_app
buildozer android debug

# APK will be at:
# bin/ephemeris-1.0-arm64-v8a_debug.apk
```

### Option 2: Using Termux on Android (No PC needed!)

1. Install Termux from F-Droid (NOT Play Store)
2. Run these commands in Termux:

```bash
pkg update
pkg install python build-essential git libffi openssl
pip install buildozer cython

# Clone or copy the ephemeris_app folder
cd ephemeris_app
buildozer android debug

# Wait ~30 minutes (first build downloads Android SDK/NDK)
# APK will be in bin/ folder
```

### Option 3: Using Google Colab (Free Cloud Build)

Upload these files to Google Colab and run:
```python
!pip install buildozer cython
!apt-get update
!apt-get install -y git zip unzip openjdk-17-jdk autoconf libtool pkg-config zlib1g-dev libncurses5-dev libncursesw5-dev libtinfo5 cmake libffi-dev libssl-dev

# Upload files, then:
!buildozer android debug
# Download the APK from the file browser
```

### Option 4: Using GitHub Actions (Free CI/CD)

Create `.github/workflows/build.yml` in a GitHub repo with these files:

```yaml
name: Build APK
on: [push]
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - uses: actions/setup-python@v4
        with:
          python-version: '3.10'
      - run: pip install buildozer cython
      - run: sudo apt-get update && sudo apt-get install -y git zip unzip openjdk-17-jdk autoconf libtool pkg-config zlib1g-dev libncurses5-dev libncursesw5-dev libtinfo5 cmake libffi-dev libssl-dev
      - run: cd ephemeris_app && buildozer android debug
      - uses: actions/upload-artifact@v3
        with:
          name: apk
          path: ephemeris_app/bin/*.apk
```

Push to GitHub and the APK will be built automatically!

## Features
- Real-time planetary positions (Sun, Moon, Mercury, Venus, Mars, Jupiter, Saturn, Uranus, Neptune, Pluto, North Node, Chiron)
- Sign, degree, house placement
- Retrograde detection
- Auto-refresh every 5 seconds
- Works completely offline
- Dark theme
