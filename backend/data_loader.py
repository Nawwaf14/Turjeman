"""
Quran Data Loader Module
========================
Handles loading and indexing Quran data from JSON for efficient lookup.
"""

import json
import os
from typing import Dict, List, Optional, Tuple
from dataclasses import dataclass


@dataclass
class Ayah:
    """Represents a single Ayah (verse) from the Quran."""
    surah_number: int
    surah_name: str
    surah_name_en: str
    ayah_number: int
    arabic: str
    translation: str
    tafsir: str
    
    def to_dict(self) -> dict:
        """Convert Ayah to dictionary for JSON serialization."""
        return {
            "surah_number": self.surah_number,
            "surah_name": self.surah_name,
            "surah_name_en": self.surah_name_en,
            "ayah_number": self.ayah_number,
            "arabic_text": self.arabic,
            "translation": self.translation,
            "tafsir": self.tafsir
        }


class QuranDataLoader:
    """
    Loads and provides access to Quran data.
    
    Provides:
    - O(1) lookup by Surah and Ayah number
    - Full text corpus for fuzzy matching
    - Sequential iteration support
    """
    
    def __init__(self, data_path: Optional[str] = None):
        """
        Initialize the data loader.
        
        Args:
            data_path: Path to quran_data.json. If None, uses default path.
        """
        if data_path is None:
            # Default path relative to this file
            current_dir = os.path.dirname(os.path.abspath(__file__))
            data_path = os.path.join(current_dir, "data", "quran_data.json")
        
        self.data_path = data_path
        
        # Main storage: indexed by (surah_number, ayah_number)
        self._ayah_index: Dict[Tuple[int, int], Ayah] = {}
        
        # Sequential list for iteration and context-aware searching
        self._ayah_list: List[Ayah] = []
        
        # Text corpus: maps normalized Arabic text to Ayah for fuzzy matching
        self._text_corpus: Dict[str, Ayah] = {}
        
        # Word-to-Ayah mapping for efficient word-based lookup
        self._word_index: Dict[str, List[Ayah]] = {}
        
        # Load data on initialization
        self._load_data()
    
    def _normalize_arabic(self, text: str) -> str:
        """
        Normalize Arabic text for better matching.
        
        Removes diacritics (tashkeel) and normalizes characters.
        """
        # Remove common diacritical marks
        diacritics = [
            '\u064B',  # Fathatan
            '\u064C',  # Dammatan
            '\u064D',  # Kasratan
            '\u064E',  # Fatha
            '\u064F',  # Damma
            '\u0650',  # Kasra
            '\u0651',  # Shadda
            '\u0652',  # Sukun
            '\u0653',  # Maddah
            '\u0654',  # Hamza above
            '\u0655',  # Hamza below
            '\u0656',  # Subscript alef
            '\u0670',  # Superscript alef
        ]
        
        normalized = text
        for diacritic in diacritics:
            normalized = normalized.replace(diacritic, '')
        
        # Normalize some Arabic characters
        # Alef variations -> plain Alef
        normalized = normalized.replace('أ', 'ا')
        normalized = normalized.replace('إ', 'ا')
        normalized = normalized.replace('آ', 'ا')
        normalized = normalized.replace('ٱ', 'ا')
        
        # Teh marbuta -> Heh
        normalized = normalized.replace('ة', 'ه')
        
        # Alef maksura -> Ya
        normalized = normalized.replace('ى', 'ي')
        
        return normalized.strip()
    
    def _load_data(self) -> None:
        """Load Quran data from JSON file and build indices."""
        try:
            with open(self.data_path, 'r', encoding='utf-8') as f:
                data = json.load(f)
        except FileNotFoundError:
            print(f"Warning: Quran data file not found at {self.data_path}")
            return
        except json.JSONDecodeError as e:
            print(f"Error parsing Quran data: {e}")
            return
        
        # Process each Surah and Ayah
        for surah in data.get("surahs", []):
            surah_number = surah["number"]
            surah_name = surah["name"]
            surah_name_en = surah["name_en"]
            
            for ayah_data in surah.get("ayahs", []):
                ayah = Ayah(
                    surah_number=surah_number,
                    surah_name=surah_name,
                    surah_name_en=surah_name_en,
                    ayah_number=ayah_data["number"],
                    arabic=ayah_data["arabic"],
                    translation=ayah_data["translation"],
                    tafsir=ayah_data["tafsir"]
                )
                
                # Index by (surah, ayah) tuple
                key = (surah_number, ayah_data["number"])
                self._ayah_index[key] = ayah
                
                # Add to sequential list
                self._ayah_list.append(ayah)
                
                # Index by normalized text
                normalized = self._normalize_arabic(ayah.arabic)
                self._text_corpus[normalized] = ayah
                
                # Build word index
                words = normalized.split()
                for word in words:
                    if word not in self._word_index:
                        self._word_index[word] = []
                    self._word_index[word].append(ayah)
        
        print(f"Loaded {len(self._ayah_list)} Ayahs from {len(data.get('surahs', []))} Surahs")
    
    def get_ayah(self, surah: int, ayah: int) -> Optional[Ayah]:
        """
        Get a specific Ayah by Surah and Ayah number.
        
        Args:
            surah: Surah number (1-114)
            ayah: Ayah number within the Surah
            
        Returns:
            Ayah object if found, None otherwise
        """
        return self._ayah_index.get((surah, ayah))
    
    def get_next_ayah(self, surah: int, ayah: int) -> Optional[Ayah]:
        """
        Get the next Ayah after the specified one.
        
        Handles Surah boundaries (moves to next Surah if needed).
        
        Args:
            surah: Current Surah number
            ayah: Current Ayah number
            
        Returns:
            Next Ayah if exists, None otherwise
        """
        # Try next ayah in same surah
        next_ayah = self.get_ayah(surah, ayah + 1)
        if next_ayah:
            return next_ayah
        
        # Try first ayah of next surah
        return self.get_ayah(surah + 1, 1)
    
    def get_all_ayahs(self) -> List[Ayah]:
        """Get all Ayahs in sequential order."""
        return self._ayah_list.copy()
    
    def get_text_corpus(self) -> Dict[str, Ayah]:
        """Get the normalized text corpus for fuzzy matching."""
        return self._text_corpus
    
    def get_word_index(self) -> Dict[str, List[Ayah]]:
        """Get the word-to-Ayah index."""
        return self._word_index
    
    def get_ayahs_by_surah(self, surah_number: int) -> List[Ayah]:
        """Get all Ayahs for a specific Surah."""
        return [
            ayah for ayah in self._ayah_list 
            if ayah.surah_number == surah_number
        ]
    
    def normalize_text(self, text: str) -> str:
        """Public method to normalize Arabic text."""
        return self._normalize_arabic(text)


# Singleton instance for global access
_loader_instance: Optional[QuranDataLoader] = None


def get_quran_loader(data_path: Optional[str] = None) -> QuranDataLoader:
    """
    Get the global QuranDataLoader instance (singleton pattern).
    
    Args:
        data_path: Optional custom path to quran_data.json
        
    Returns:
        QuranDataLoader instance
    """
    global _loader_instance
    if _loader_instance is None:
        _loader_instance = QuranDataLoader(data_path)
    return _loader_instance
