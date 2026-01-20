# Turjuman Al-Quran

A real-time Quran recitation recognizer that listens to audio, transcribes it using AI, matches it with Quranic text, and displays the current Ayah along with its translation and Tafsir.

![Turjuman Al-Quran](https://img.shields.io/badge/Flutter-3.2+-blue?logo=flutter)
![Python](https://img.shields.io/badge/Python-3.10+-yellow?logo=python)
![FastAPI](https://img.shields.io/badge/FastAPI-0.109+-green?logo=fastapi)

## Features

- 🎤 **Real-time Audio Recognition**: Stream audio from your device's microphone
- 🧠 **AI-Powered Transcription**: Uses OpenAI Whisper for accurate Arabic speech-to-text
- 📖 **Smart Matching**: Sequential fuzzy matching algorithm that follows recitation flow
- 🌐 **Bilingual Support**: English and Arabic interface
- 📱 **Karaoke-Style UI**: Split-screen display of Arabic text, translation, and Tafsir

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     Flutter Mobile App                          │
│  ┌──────────┐    ┌─────────────┐    ┌────────────────────────┐ │
│  │   Mic    │───▶│ Audio Stream│───▶│  WebSocket Client      │ │
│  └──────────┘    └─────────────┘    └──────────┬─────────────┘ │
│                                                 │               │
│  ┌────────────────────────────────────────────┐│               │
│  │               BLoC State                    ││               │
│  │  (Listening → Processing → Loaded)          ││               │
│  └────────────────────────────────────────────┘│               │
│                                                 │               │
│  ┌────────────────────────────────────────────┐│               │
│  │          Split Screen UI                    ││               │
│  │  ┌─────────────────────────────────────┐   ││               │
│  │  │         Arabic Ayah                  │   ││               │
│  │  ├─────────────────────────────────────┤   ││               │
│  │  │         Translation                  │   ││               │
│  │  ├─────────────────────────────────────┤   ││               │
│  │  │           Tafsir                     │   ││               │
│  │  └─────────────────────────────────────┘   ││               │
│  └────────────────────────────────────────────┘│               │
└─────────────────────────────────────────────────┼───────────────┘
                                                  │ WebSocket
┌─────────────────────────────────────────────────▼───────────────┐
│                     Python Backend                              │
│  ┌─────────────┐    ┌──────────────┐    ┌─────────────────────┐│
│  │  FastAPI    │───▶│   Whisper    │───▶│   QuranMatcher      ││
│  │  WebSocket  │    │   (STT)      │    │   (Fuzzy Logic)     ││
│  └─────────────┘    └──────────────┘    └──────────┬──────────┘│
│                                                     │           │
│  ┌──────────────────────────────────────────────────▼─────────┐│
│  │                    Quran Data                               ││
│  │  (Arabic Text + Translation + Tafsir indexed for search)   ││
│  └─────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────┘
```

## Project Structure

```
ترجمان القران/
├── backend/
│   ├── main.py              # FastAPI app with WebSocket endpoint
│   ├── matcher.py           # QuranMatcher with fuzzy matching
│   ├── data_loader.py       # Quran data loading utilities
│   ├── requirements.txt     # Python dependencies
│   └── data/
│       └── quran_data.json  # Quran text, translations, tafsir
│
├── frontend/
│   └── turjuman_app/
│       ├── lib/
│       │   ├── main.dart           # App entry point
│       │   ├── l10n/               # Localization files
│       │   ├── bloc/               # State management
│       │   ├── models/             # Data models
│       │   ├── services/           # Audio & WebSocket
│       │   └── screens/            # UI screens
│       └── pubspec.yaml
│
└── README.md
```

## Setup Instructions

### Prerequisites

- **Python 3.10+** with pip
- **Flutter 3.2+** with Dart SDK
- **A microphone-enabled device** (physical device recommended for testing)

### Backend Setup

1. **Navigate to backend directory:**
   ```powershell
   cd "d:\ترجمان القران\backend"
   ```

2. **Create a virtual environment (recommended):**
   ```powershell
   python -m venv venv
   .\venv\Scripts\Activate
   ```

3. **Install dependencies:**
   ```powershell
   pip install -r requirements.txt
   ```
   
   > ⚠️ **Note:** `faster-whisper` requires additional setup. If you encounter issues:
   > - Install Visual C++ Build Tools
   > - Or use standard `openai-whisper` instead

4. **Test the matcher (optional):**
   ```powershell
   python main.py
   ```

5. **Start the server:**
   ```powershell
   uvicorn main:app --host 0.0.0.0 --port 8000 --reload
   ```

6. **Verify the server is running:**
   - Open http://localhost:8000 in your browser
   - You should see the API info JSON

### Frontend Setup

1. **Navigate to Flutter app directory:**
   ```powershell
   cd "d:\ترجمان القران\frontend\turjuman_app"
   ```

2. **Get dependencies:**
   ```powershell
   flutter pub get
   ```

3. **Create assets directory (for fonts):**
   ```powershell
   mkdir assets\fonts
   ```
   
   > The app uses Google Fonts which download automatically. Custom fonts are optional.

4. **Run the app:**
   ```powershell
   # For web (easiest for testing):
   flutter run -d chrome
   
   # For Android emulator:
   flutter run -d emulator-5554
   
   # For physical device:
   flutter run -d <device-id>
   ```

### Connecting Mobile Device to Local Backend

When testing on a physical device or emulator, you need to connect to your computer's local IP:

1. **Find your local IP address:**
   ```powershell
   ipconfig
   ```
   Look for "IPv4 Address" under your active network adapter (e.g., `192.168.1.100`)

2. **Update the server address in the app:**
   - Tap the ⚙️ Settings icon in the app
   - Change `ws://localhost:8000/ws/audio` to `ws://YOUR-IP:8000/ws/audio`
   - Example: `ws://192.168.1.100:8000/ws/audio`

3. **Ensure your firewall allows connections on port 8000**

### Android-Specific Setup

For Android, add microphone permission to `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
<uses-permission android:name="android.permission.INTERNET"/>
```

## The Matching Algorithm Explained

### Sequential Sliding Window with Fuzzy Matching

The `QuranMatcher` class uses a sophisticated algorithm to handle the inherent inaccuracies in speech recognition:

```
┌─────────────────────────────────────────────────────────────┐
│                    Word Buffer (10 words)                   │
│  ["بسم", "الله", "الرحمن", "الرحيم", "الحمد", ...]         │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
           ┌──────────────────────────────────────┐
           │         Context Locked?              │
           │  (Previously matched to Ayah?)       │
           └──────────────────────────────────────┘
                    │                    │
                   Yes                  No
                    │                    │
                    ▼                    ▼
    ┌────────────────────────┐  ┌────────────────────────┐
    │  Search Next Expected  │  │   Global Fuzzy Search  │
    │  Ayah First (Fast!)    │  │   Across All Ayahs     │
    └────────────────────────┘  └────────────────────────┘
                    │                    │
                    └─────────┬──────────┘
                              ▼
           ┌──────────────────────────────────────┐
           │  Fuzzy Match Score >= 75%?           │
           │  (using token_set_ratio)             │
           └──────────────────────────────────────┘
                              │
                             Yes
                              ▼
           ┌──────────────────────────────────────┐
           │  Lock Context to Matched Ayah        │
           │  Return Ayah Data                    │
           └──────────────────────────────────────┘
```

#### Key Features:

1. **Word Buffer**: Maintains the last 10 words for context
2. **Arabic Normalization**: Removes diacritics (tashkeel) for better matching
3. **Context Locking**: After finding an Ayah, prioritizes searching for the next one
4. **Fuzzy Matching**: Uses Levenshtein distance for error tolerance
5. **Token Set Ratio**: Handles word order variations

## API Reference

### REST Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/` | GET | API information |
| `/health` | GET | Health check |
| `/api/surah/{number}` | GET | Get all Ayahs in a Surah |
| `/api/ayah/{surah}/{ayah}` | GET | Get specific Ayah |

### WebSocket Protocol

**Endpoint:** `ws://host:8000/ws/audio`

**Client → Server:**
- Binary: PCM audio chunks (16kHz, mono, 16-bit)
- Text: Commands (`reset`, `stats`, `ping`)

**Server → Client:**
```json
{
  "surah_number": 1,
  "surah_name": "الفاتحة",
  "surah_name_en": "Al-Fatiha",
  "ayah_number": 1,
  "arabic_text": "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
  "translation": "In the name of Allah, the Most Gracious, the Most Merciful.",
  "tafsir": "This is the Basmalah...",
  "confidence": 95.5,
  "matched_text": "بسم الله الرحمن الرحيم"
}
```

## Troubleshooting

### Common Issues

1. **"faster-whisper not installed"**
   - Solution: The backend will use mock transcription. Install faster-whisper or openai-whisper for real transcription.

2. **WebSocket connection fails**
   - Check your firewall settings
   - Verify the IP address is correct
   - Ensure the backend is running

3. **Microphone permission denied**
   - On Android: Check app permissions in Settings
   - On iOS: Add microphone usage description in Info.plist

4. **No Ayah detected**
   - Recite clearly and at a moderate pace
   - Ensure you're reciting from the available Surahs in the dataset

## Extending the Dataset

The MVP includes Al-Fatiha, parts of Al-Baqarah, and the last three Surahs. To add more:

1. Edit `backend/data/quran_data.json`
2. Follow the existing structure:
   ```json
   {
     "number": 1,
     "arabic": "...",
     "translation": "...",
     "tafsir": "..."
   }
   ```

## License

This project is for educational purposes. Quran text and translations should be used with respect.

---

**بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ**
#   T u r j e m a n  
 "# Turjeman" 
