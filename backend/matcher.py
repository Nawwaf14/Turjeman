"""
QuranMatcher: Sequential Sliding Window with Fuzzy Matching
============================================================

This module implements the core matching algorithm for recognizing
Quran recitation from transcribed audio.

Algorithm Strategy:
-------------------
1. Maintain a rolling buffer of the last N recognized words
2. Compare buffer against Quran text using Levenshtein distance (fuzzy matching)
3. Once a match is found, "lock" onto that context to prioritize 
   searching for subsequent Ayahs (improves speed and accuracy)
4. If no match in context, expand search gradually

Key Features:
- Handles Whisper transcription errors through fuzzy matching
- Context-aware sequential matching for recitation flow
- Automatic Arabic text normalization
- Configurable match thresholds and buffer sizes
"""

from typing import Optional, List, Tuple, Dict
from dataclasses import dataclass
from thefuzz import fuzz
from thefuzz import process
import time

from data_loader import QuranDataLoader, Ayah, get_quran_loader


@dataclass
class MatchResult:
    """Represents a successful match result."""
    ayah: Ayah
    confidence: float  # 0-100 match score
    matched_text: str  # The portion of text that matched
    
    def to_dict(self) -> dict:
        """Convert to dictionary for JSON response."""
        result = self.ayah.to_dict()
        result["confidence"] = self.confidence
        result["matched_text"] = self.matched_text
        return result


class QuranMatcher:
    """
    Sequential Sliding Window Fuzzy Matcher for Quran Recitation.
    
    This class maintains state across multiple transcription chunks
    to provide context-aware matching that follows the recitation flow.
    
    Usage:
        matcher = QuranMatcher()
        
        # Process each transcription chunk
        result = matcher.process_transcription("بسم الله الرحمن")
        if result:
            print(f"Matched: {result.ayah.surah_name} - Ayah {result.ayah.ayah_number}")
    """
    
    # Configuration constants
    DEFAULT_BUFFER_SIZE = 10  # Number of words to keep in buffer
    FUZZY_THRESHOLD = 75  # Minimum score for a match (0-100)
    HIGH_CONFIDENCE_THRESHOLD = 90  # Score to immediately accept match
    CONTEXT_LOCK_TIMEOUT = 15.0  # Seconds before context lock expires
    CONTEXT_SEARCH_RANGE = 5  # Number of Ayahs to search around locked position
    
    def __init__(
        self,
        data_loader: Optional[QuranDataLoader] = None,
        buffer_size: int = DEFAULT_BUFFER_SIZE,
        fuzzy_threshold: int = FUZZY_THRESHOLD
    ):
        """
        Initialize the QuranMatcher.
        
        Args:
            data_loader: QuranDataLoader instance. Uses global singleton if None.
            buffer_size: Number of words to maintain in the sliding window.
            fuzzy_threshold: Minimum fuzzy match score (0-100) to consider a match.
        """
        self.loader = data_loader or get_quran_loader()
        self.buffer_size = buffer_size
        self.fuzzy_threshold = fuzzy_threshold
        
        # Word buffer for sliding window
        self._word_buffer: List[str] = []
        
        # Context lock state
        self._locked_surah: Optional[int] = None
        self._locked_ayah: Optional[int] = None
        self._last_match_time: float = 0.0
        
        # Precompute search corpus
        self._prepare_search_corpus()
        
        # Statistics
        self._total_searches = 0
        self._context_hits = 0
    
    def _prepare_search_corpus(self) -> None:
        """Prepare the search corpus with normalized Ayah texts."""
        self._search_corpus: Dict[str, Ayah] = {}
        
        for ayah in self.loader.get_all_ayahs():
            normalized = self.loader.normalize_text(ayah.arabic)
            # Store full normalized text
            self._search_corpus[normalized] = ayah
            
            # Also store first few words for partial matching
            words = normalized.split()
            if len(words) >= 3:
                partial = ' '.join(words[:3])
                key = f"partial:{partial}"
                self._search_corpus[key] = ayah
    
    def reset(self) -> None:
        """Reset the matcher state, clearing buffer and context lock."""
        self._word_buffer.clear()
        self._locked_surah = None
        self._locked_ayah = None
        self._last_match_time = 0.0
    
    def _add_to_buffer(self, text: str) -> None:
        """
        Add transcribed text to the word buffer.
        
        Normalizes the text and maintains buffer size limit.
        """
        # Normalize and split into words
        normalized = self.loader.normalize_text(text)
        words = normalized.split()
        
        # Add words to buffer
        self._word_buffer.extend(words)
        
        # Trim buffer if exceeds size
        if len(self._word_buffer) > self.buffer_size:
            excess = len(self._word_buffer) - self.buffer_size
            self._word_buffer = self._word_buffer[excess:]
    
    def _is_context_locked(self) -> bool:
        """Check if we have a valid context lock."""
        if self._locked_surah is None or self._locked_ayah is None:
            return False
        
        # Check if lock has expired
        elapsed = time.time() - self._last_match_time
        if elapsed > self.CONTEXT_LOCK_TIMEOUT:
            # Lock expired, clear it
            self._locked_surah = None
            self._locked_ayah = None
            return False
        
        return True
    
    def _get_buffer_text(self) -> str:
        """Get current buffer contents as a single string."""
        return ' '.join(self._word_buffer)
    
    def _search_in_context(self, buffer_text: str) -> Optional[MatchResult]:
        """
        Search for a match within the locked context.
        
        Prioritizes the next expected Ayah, then searches nearby Ayahs.
        
        Args:
            buffer_text: Normalized text from the buffer
            
        Returns:
            MatchResult if found, None otherwise
        """
        if not self._is_context_locked():
            return None
        
        # First, check the next expected Ayah (most likely match)
        next_ayah = self.loader.get_next_ayah(self._locked_surah, self._locked_ayah)
        if next_ayah:
            score = self._fuzzy_match(buffer_text, next_ayah)
            if score >= self.fuzzy_threshold:
                self._context_hits += 1
                return MatchResult(
                    ayah=next_ayah,
                    confidence=score,
                    matched_text=buffer_text
                )
        
        # Also check current Ayah (in case of repetition or slow recitation)
        current_ayah = self.loader.get_ayah(self._locked_surah, self._locked_ayah)
        if current_ayah:
            score = self._fuzzy_match(buffer_text, current_ayah)
            if score >= self.fuzzy_threshold:
                return MatchResult(
                    ayah=current_ayah,
                    confidence=score,
                    matched_text=buffer_text
                )
        
        # Search nearby Ayahs in the same Surah
        candidates = self._get_nearby_ayahs()
        for ayah in candidates:
            score = self._fuzzy_match(buffer_text, ayah)
            if score >= self.fuzzy_threshold:
                return MatchResult(
                    ayah=ayah,
                    confidence=score,
                    matched_text=buffer_text
                )
        
        return None
    
    def _get_nearby_ayahs(self) -> List[Ayah]:
        """Get Ayahs near the locked position for context search."""
        if not self._locked_surah:
            return []
        
        nearby = []
        for offset in range(-self.CONTEXT_SEARCH_RANGE, self.CONTEXT_SEARCH_RANGE + 1):
            if offset in (0, 1):  # Skip current and next (already checked)
                continue
            ayah = self.loader.get_ayah(
                self._locked_surah,
                self._locked_ayah + offset
            )
            if ayah:
                nearby.append(ayah)
        
        return nearby
    
    def _fuzzy_match(self, buffer_text: str, ayah: Ayah) -> float:
        """
        Calculate fuzzy match score between buffer text and an Ayah.
        
        Uses token set ratio for handling partial matches and word order variations.
        
        Args:
            buffer_text: Normalized transcription text
            ayah: Ayah to compare against
            
        Returns:
            Match score (0-100)
        """
        ayah_text = self.loader.normalize_text(ayah.arabic)
        
        # Use token_set_ratio for flexibility with word order and partial matches
        # This handles cases where Whisper might miss or reorder words
        score = fuzz.token_set_ratio(buffer_text, ayah_text)
        
        # Also try partial ratio for substring matching
        partial_score = fuzz.partial_ratio(buffer_text, ayah_text)
        
        # Take the higher score
        return max(score, partial_score)
    
    def _global_search(self, buffer_text: str) -> Optional[MatchResult]:
        """
        Perform a global search across all Ayahs.
        
        Uses fuzzy matching with the best match being returned.
        
        Args:
            buffer_text: Normalized transcription text
            
        Returns:
            MatchResult if found above threshold, None otherwise
        """
        best_match: Optional[MatchResult] = None
        best_score = 0
        
        for ayah in self.loader.get_all_ayahs():
            score = self._fuzzy_match(buffer_text, ayah)
            
            # If we find a very high confidence match, accept immediately
            if score >= self.HIGH_CONFIDENCE_THRESHOLD:
                return MatchResult(
                    ayah=ayah,
                    confidence=score,
                    matched_text=buffer_text
                )
            
            # Track best match
            if score > best_score and score >= self.fuzzy_threshold:
                best_score = score
                best_match = MatchResult(
                    ayah=ayah,
                    confidence=score,
                    matched_text=buffer_text
                )
        
        return best_match
    
    def _update_context_lock(self, ayah: Ayah) -> None:
        """Update the context lock to a new Ayah."""
        self._locked_surah = ayah.surah_number
        self._locked_ayah = ayah.ayah_number
        self._last_match_time = time.time()
    
    def process_transcription(self, text: str) -> Optional[MatchResult]:
        """
        Process a transcription chunk and attempt to match it.
        
        This is the main entry point for the matching algorithm.
        
        Algorithm:
        1. Add new text to the sliding window buffer
        2. If context is locked, search within context first
        3. If no context match, perform global search
        4. Update context lock on successful match
        
        Args:
            text: Transcribed Arabic text from Whisper
            
        Returns:
            MatchResult if a match is found, None otherwise
        """
        if not text or not text.strip():
            return None
        
        self._total_searches += 1
        
        # Add to buffer
        self._add_to_buffer(text)
        
        # Need minimum words for meaningful matching
        if len(self._word_buffer) < 2:
            return None
        
        buffer_text = self._get_buffer_text()
        
        # Try context-aware search first (faster)
        if self._is_context_locked():
            result = self._search_in_context(buffer_text)
            if result:
                self._update_context_lock(result.ayah)
                return result
        
        # Fall back to global search
        result = self._global_search(buffer_text)
        if result:
            self._update_context_lock(result.ayah)
            # Clear buffer after successful match to avoid re-matching
            self._word_buffer.clear()
            return result
        
        return None
    
    def get_stats(self) -> dict:
        """Get matcher statistics."""
        context_hit_rate = 0
        if self._total_searches > 0:
            context_hit_rate = self._context_hits / self._total_searches * 100
        
        return {
            "total_searches": self._total_searches,
            "context_hits": self._context_hits,
            "context_hit_rate": f"{context_hit_rate:.1f}%",
            "buffer_size": len(self._word_buffer),
            "is_context_locked": self._is_context_locked(),
            "locked_position": (
                f"Surah {self._locked_surah}, Ayah {self._locked_ayah}"
                if self._is_context_locked() else None
            )
        }


def create_matcher(
    buffer_size: int = QuranMatcher.DEFAULT_BUFFER_SIZE,
    fuzzy_threshold: int = QuranMatcher.FUZZY_THRESHOLD
) -> QuranMatcher:
    """
    Factory function to create a QuranMatcher instance.
    
    Args:
        buffer_size: Size of the sliding word window
        fuzzy_threshold: Minimum match score (0-100)
        
    Returns:
        Configured QuranMatcher instance
    """
    return QuranMatcher(
        buffer_size=buffer_size,
        fuzzy_threshold=fuzzy_threshold
    )
