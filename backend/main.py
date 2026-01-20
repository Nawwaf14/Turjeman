"""
Turjuman Al-Quran Backend Server
================================

FastAPI application providing real-time Quran recitation recognition
via WebSocket communication.

Features:
- WebSocket endpoint for continuous audio streaming
- Integration with Whisper for speech-to-text
- Fuzzy matching algorithm for Quran verse identification
- Real-time response with Ayah text, translation, and Tafsir

Run with:
    uvicorn main:app --host 0.0.0.0 --port 8000 --reload
"""

import asyncio
import io
import json
import logging
import wave
from typing import Optional
from contextlib import asynccontextmanager

import numpy as np
from fastapi import FastAPI, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware

# Conditional import for Whisper (handle if not installed)
try:
    from faster_whisper import WhisperModel
    WHISPER_AVAILABLE = True
except ImportError:
    WHISPER_AVAILABLE = False
    print("Warning: faster-whisper not installed. Using mock transcription.")

from matcher import QuranMatcher, create_matcher
from data_loader import get_quran_loader

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


# =============================================================================
# Whisper Transcription Service
# =============================================================================

class WhisperTranscriber:
    """
    Handles audio transcription using OpenAI Whisper.
    
    Uses faster-whisper for optimized performance.
    Falls back to mock transcription if Whisper is not available.
    """
    
    # Audio configuration expected from client
    SAMPLE_RATE = 16000  # 16 kHz
    CHANNELS = 1  # Mono
    SAMPLE_WIDTH = 2  # 16-bit PCM
    
    def __init__(self, model_size: str = "base"):
        """
        Initialize the Whisper transcriber.
        
        Args:
            model_size: Whisper model size ('tiny', 'base', 'small', 'medium', 'large')
        """
        self.model: Optional[WhisperModel] = None
        self.model_size = model_size
        
        if WHISPER_AVAILABLE:
            try:
                logger.info(f"Loading Whisper model: {model_size}")
                # Use CPU; set device="cuda" for GPU acceleration
                self.model = WhisperModel(
                    model_size,
                    device="cpu",
                    compute_type="int8"  # Use int8 for faster CPU inference
                )
                logger.info("Whisper model loaded successfully")
            except Exception as e:
                logger.error(f"Failed to load Whisper model: {e}")
                self.model = None
    
    def transcribe(self, audio_data: bytes) -> str:
        """
        Transcribe audio bytes to Arabic text.
        
        Args:
            audio_data: Raw PCM audio bytes (16kHz, mono, 16-bit)
            
        Returns:
            Transcribed Arabic text
        """
        if self.model is None:
            # Mock transcription for testing without Whisper
            return self._mock_transcribe()
        
        try:
            # Convert bytes to numpy array
            audio_np = np.frombuffer(audio_data, dtype=np.int16).astype(np.float32)
            # Normalize to [-1, 1]
            audio_np = audio_np / 32768.0
            
            # Transcribe with Whisper
            # Set language to Arabic for better accuracy
            segments, info = self.model.transcribe(
                audio_np,
                language="ar",
                beam_size=5,
                vad_filter=True,  # Filter out non-speech
                vad_parameters=dict(
                    min_silence_duration_ms=500,
                    speech_pad_ms=200
                )
            )
            
            # Combine all segments
            text = " ".join([segment.text for segment in segments])
            return text.strip()
            
        except Exception as e:
            logger.error(f"Transcription error: {e}")
            return ""
    
    def _mock_transcribe(self) -> str:
        """
        Return mock transcription for testing.
        
        In production, this would never be called.
        """
        # Return random Quranic phrases for testing
        mock_phrases = [
            "بسم الله الرحمن الرحيم",
            "الحمد لله رب العالمين",
            "الرحمن الرحيم",
            "مالك يوم الدين",
            "إياك نعبد وإياك نستعين",
        ]
        import random
        return random.choice(mock_phrases)


# =============================================================================
# Connection Manager
# =============================================================================

class ConnectionManager:
    """Manages WebSocket connections for multiple clients."""
    
    def __init__(self):
        self.active_connections: dict[str, WebSocket] = {}
        self.matchers: dict[str, QuranMatcher] = {}
    
    async def connect(self, websocket: WebSocket, client_id: str):
        """Accept a new WebSocket connection."""
        await websocket.accept()
        self.active_connections[client_id] = websocket
        # Create a new matcher instance for this client
        self.matchers[client_id] = create_matcher()
        logger.info(f"Client connected: {client_id}")
    
    def disconnect(self, client_id: str):
        """Handle client disconnection."""
        if client_id in self.active_connections:
            del self.active_connections[client_id]
        if client_id in self.matchers:
            del self.matchers[client_id]
        logger.info(f"Client disconnected: {client_id}")
    
    def get_matcher(self, client_id: str) -> Optional[QuranMatcher]:
        """Get the matcher instance for a client."""
        return self.matchers.get(client_id)
    
    async def send_match(self, client_id: str, data: dict):
        """Send match result to a specific client."""
        websocket = self.active_connections.get(client_id)
        if websocket:
            await websocket.send_json(data)
    
    async def send_error(self, client_id: str, error: str):
        """Send error message to client."""
        websocket = self.active_connections.get(client_id)
        if websocket:
            await websocket.send_json({"error": error})


# =============================================================================
# Application Setup
# =============================================================================

# Global instances
manager = ConnectionManager()
transcriber: Optional[WhisperTranscriber] = None


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan handler for startup/shutdown."""
    global transcriber
    
    # Startup
    logger.info("Starting Turjuman Al-Quran server...")
    
    # Initialize Quran data loader
    loader = get_quran_loader()
    logger.info("Quran data loaded")
    
    # Initialize Whisper transcriber
    # Use 'base' model for balance of speed/accuracy
    # Options: tiny, base, small, medium, large
    transcriber = WhisperTranscriber(model_size="base")
    
    yield
    
    # Shutdown
    logger.info("Shutting down server...")


# Create FastAPI app
app = FastAPI(
    title="Turjuman Al-Quran API",
    description="Real-time Quran recitation recognition service",
    version="1.0.0",
    lifespan=lifespan
)

# Configure CORS for mobile app access
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # In production, specify your domains
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# =============================================================================
# REST Endpoints
# =============================================================================

@app.get("/")
async def root():
    """Root endpoint with API information."""
    return {
        "name": "Turjuman Al-Quran API",
        "version": "1.0.0",
        "description": "Real-time Quran recitation recognition",
        "websocket_endpoint": "/ws/audio",
        "status": "operational"
    }


@app.get("/health")
async def health_check():
    """Health check endpoint."""
    return {
        "status": "healthy",
        "whisper_available": WHISPER_AVAILABLE,
        "active_connections": len(manager.active_connections)
    }


@app.get("/api/surah/{surah_number}")
async def get_surah(surah_number: int):
    """Get all Ayahs for a specific Surah."""
    loader = get_quran_loader()
    ayahs = loader.get_ayahs_by_surah(surah_number)
    
    if not ayahs:
        return {"error": f"Surah {surah_number} not found"}
    
    return {
        "surah_number": surah_number,
        "surah_name": ayahs[0].surah_name,
        "surah_name_en": ayahs[0].surah_name_en,
        "ayahs": [ayah.to_dict() for ayah in ayahs]
    }


@app.get("/api/ayah/{surah_number}/{ayah_number}")
async def get_ayah(surah_number: int, ayah_number: int):
    """Get a specific Ayah."""
    loader = get_quran_loader()
    ayah = loader.get_ayah(surah_number, ayah_number)
    
    if not ayah:
        return {"error": f"Ayah not found: Surah {surah_number}, Ayah {ayah_number}"}
    
    return ayah.to_dict()


# =============================================================================
# WebSocket Endpoint
# =============================================================================

@app.websocket("/ws/audio")
async def websocket_audio_endpoint(websocket: WebSocket):
    """
    WebSocket endpoint for real-time audio streaming and recognition.
    
    Protocol:
    ---------
    1. Client connects and sends audio chunks (binary)
    2. Server transcribes and matches against Quran text
    3. Server sends JSON response with match results
    
    Audio Format:
    -------------
    - Sample Rate: 16000 Hz
    - Channels: 1 (mono)  
    - Bit Depth: 16-bit PCM
    - Chunk Size: ~4000 bytes recommended (125ms of audio)
    
    Response Format:
    ----------------
    {
        "surah_number": 1,
        "surah_name": "الفاتحة",
        "surah_name_en": "Al-Fatiha",
        "ayah_number": 1,
        "arabic_text": "...",
        "translation": "...",
        "tafsir": "...",
        "confidence": 95.5,
        "matched_text": "..."
    }
    
    Or if no match:
    {
        "status": "listening",
        "message": "No match found yet"
    }
    
    Or on error:
    {
        "error": "Error message"
    }
    """
    # Generate unique client ID
    import uuid
    client_id = str(uuid.uuid4())
    
    # Accept connection
    await manager.connect(websocket, client_id)
    
    # Audio buffer for accumulating chunks
    audio_buffer = bytearray()
    MIN_AUDIO_LENGTH = 16000 * 2 * 1  # Minimum 1 second of audio
    
    try:
        # Send connection confirmation
        await websocket.send_json({
            "status": "connected",
            "client_id": client_id,
            "message": "Ready to receive audio"
        })
        
        while True:
            # Receive audio chunk (binary data)
            data = await websocket.receive()
            
            if "bytes" in data:
                # Binary audio data
                audio_chunk = data["bytes"]
                audio_buffer.extend(audio_chunk)
                
                # Process when we have enough audio
                if len(audio_buffer) >= MIN_AUDIO_LENGTH:
                    # Transcribe audio
                    if transcriber:
                        text = transcriber.transcribe(bytes(audio_buffer))
                        
                        if text:
                            logger.info(f"Transcribed: {text}")
                            
                            # Get matcher for this client
                            matcher = manager.get_matcher(client_id)
                            if matcher:
                                # Try to match
                                result = matcher.process_transcription(text)
                                
                                if result:
                                    # Send match result
                                    await manager.send_match(
                                        client_id,
                                        result.to_dict()
                                    )
                                    logger.info(
                                        f"Match found: {result.ayah.surah_name_en} "
                                        f"Ayah {result.ayah.ayah_number} "
                                        f"(confidence: {result.confidence:.1f}%)"
                                    )
                                else:
                                    # No match yet
                                    await websocket.send_json({
                                        "status": "listening",
                                        "transcription": text,
                                        "message": "Searching for match..."
                                    })
                        
                        # Clear buffer after processing
                        audio_buffer.clear()
                
            elif "text" in data:
                # Handle text commands
                message = data["text"]
                
                if message == "reset":
                    # Reset matcher state
                    matcher = manager.get_matcher(client_id)
                    if matcher:
                        matcher.reset()
                    audio_buffer.clear()
                    await websocket.send_json({
                        "status": "reset",
                        "message": "Matcher reset successfully"
                    })
                
                elif message == "stats":
                    # Send matcher statistics
                    matcher = manager.get_matcher(client_id)
                    if matcher:
                        await websocket.send_json({
                            "status": "stats",
                            "data": matcher.get_stats()
                        })
                
                elif message == "ping":
                    await websocket.send_json({"status": "pong"})
    
    except WebSocketDisconnect:
        logger.info(f"Client {client_id} disconnected")
    except Exception as e:
        logger.error(f"WebSocket error for client {client_id}: {e}")
        try:
            await manager.send_error(client_id, str(e))
        except:
            pass
    finally:
        manager.disconnect(client_id)


# =============================================================================
# Test Utilities
# =============================================================================

async def test_matcher():
    """Test the matcher with sample input."""
    matcher = create_matcher()
    
    test_phrases = [
        "بسم الله الرحمن الرحيم",
        "الحمد لله رب العالمين",
        "الرحمن الرحيم",
        "مالك يوم الدين",
    ]
    
    print("\n=== Testing QuranMatcher ===\n")
    
    for phrase in test_phrases:
        result = matcher.process_transcription(phrase)
        if result:
            print(f"Input: {phrase}")
            print(f"Match: {result.ayah.surah_name_en} - Ayah {result.ayah.ayah_number}")
            print(f"Confidence: {result.confidence:.1f}%")
            print(f"Arabic: {result.ayah.arabic}")
            print("-" * 50)
        else:
            print(f"No match for: {phrase}")
    
    print(f"\nStats: {matcher.get_stats()}")


if __name__ == "__main__":
    import asyncio
    
    # Run test when script is executed directly
    asyncio.run(test_matcher())
