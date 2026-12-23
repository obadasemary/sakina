import hashlib
import json
import os
import subprocess
import sys
import tempfile
import unicodedata
import unittest
from pathlib import Path

import build_content as bc

REPO = Path(__file__).resolve().parents[2]
FIXTURE = REPO / "Packages/SakinaKit/Tests/SakinaKitTests/Fixtures/tanzil-passages.txt"
INPUTS = os.environ.get("WORSHIP_INPUTS")

THREE_SURAHS = (
    "بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ\r\n"
    "{قُلْ هُوَ اللَّهُ أَحَدٌ * اللَّهُ الصَّمَدُ * لَمْ يَلِدْ وَلَمْ يُولَدْ * وَلَمْ يَكُن لَّهُ كُفُوًا أَحَدٌ}\r\n\r\n"
    "بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ\r\n"
    "{قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ * مِن شَرِّ مَا خَلَقَ * وَمِن شَرِّ غَاسِقٍ إِذَا وَقَبَ"
    " * وَمِن شَرِّ النَّفَّاثَاتِ فِي الْعُقَدِ * وَمِن شَرِّ حَاسِدٍ إِذَا حَسَدَ}\r\n\r\n"
    "بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ\r\n"
    "(قُلْ أَعُوذُ بِرَبِّ النَّاسِ * مَلِكِ النَّاسِ * إِلَهِ النَّاسِ * مِن شَرِّ الْوَسْوَاسِ الْخَنَّاسِ"
    " * الَّذِي يُوَسْوِسُ فِي صُدُورِ النَّاسِ * مِنَ الْجِنَّةِ وَالنَّاسِ)"
)
AFTER_PRAYER_1 = (
    "أَسْتَغْفِرُ اللَّهَ (ثَلَاثًا)، اللَّهُمَّ أَنْتَ السَّلَامُ، وَمِنْكَ السَّلَامُ،"
    " تَبَارَكْتَ يَا ذَا الجَلَالِ وَالإِكْرَامِ"
)
AFTER_PRAYER_4 = (
    "سُبْحَانَ اللَّهُ، وَالحَمْدُ لِلَّهِ، وَاللَّهُ أَكْبَرُ (ثَلَاثًا وَثَلَاثِينَ مَرَّةً)\r\n"
    "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ المُلْكُ وَلَهُ الحَمْدُ"
    " وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ (مَرَّةً وَاحِدَةً)"
)
AFTER_PRAYER_7 = (
    "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ المُلْكُ وَلَهُ الحَمْدُ، يُحْيِي وَيُمِيتُ"
    " وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ\r\n(بَعْدَ صَلَاةِ المَغْرِبِ وَالصُّبْحِ)"
)


def nfc(text):
    return unicodedata.normalize("NFC", text)


def tanzil():
    return bc.parse_quran(FIXTURE.read_text(encoding="utf-8"))


def pieces(set_id, number, raw, count):
    return [(p.slug, nfc(p.text), p.count) for p in bc.split_entry(set_id, number, "slug", raw, count, tanzil())]


class PinnedInputs(unittest.TestCase):
    def test_a_file_with_the_pinned_hash_is_read(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "a.json"
            path.write_bytes("نص".encode())
            pinned = hashlib.sha256("نص".encode()).hexdigest()
            self.assertEqual(bc.read_pinned(path, pinned), "نص")

    def test_a_wrong_hash_stops_the_build_and_writes_nothing(self):
        with tempfile.TemporaryDirectory() as folder:
            wrong = Path(folder) / "wrong.json"
            wrong.write_text("{}", encoding="utf-8")
            out = Path(folder) / "out"
            out.mkdir()
            arguments = [f"--{name}={wrong}" for name in ("hisn", "second", "quran", "quran-data")]
            with self.assertRaisesRegex(bc.ContentError, "SHA-256"):
                bc.main([*arguments, f"--out={out}"])
            self.assertEqual(list(out.iterdir()), [])


class Splits(unittest.TestCase):
    def test_the_three_surahs_become_three_steps_with_tanzil_text(self):
        for set_id, number, count in (("morning", 3, 3), ("evening", 3, 3), ("afterPrayer", 5, 1)):
            steps = bc.split_entry(set_id, number, "slug", THREE_SURAHS, count, tanzil())
            self.assertEqual([(s.slug, s.count) for s in steps], [("ikhlas", count), ("falaq", count), ("nas", count)])
            for step, surah in zip(steps, (112, 113, 114)):
                lines = [
                    line.split("|")[2]
                    for line in FIXTURE.read_text(encoding="utf-8").splitlines()
                    if line.startswith(f"{surah}|")
                ]
                self.assertEqual(step.text.split("\n"), lines)

    def test_after_prayer_1_becomes_istighfar_three_times_then_salam(self):
        self.assertEqual(
            pieces("afterPrayer", 1, AFTER_PRAYER_1, 1),
            [
                ("istighfar", nfc("أَسْتَغْفِرُ اللَّهَ"), 3),
                ("salam", nfc("اللَّهُمَّ أَنْتَ السَّلَامُ، وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الجَلَالِ وَالإِكْرَامِ"), 1),
            ],
        )

    def test_after_prayer_4_becomes_33_33_33_and_1(self):
        self.assertEqual(
            pieces("afterPrayer", 4, AFTER_PRAYER_4, 1),
            [
                ("subhanallah", nfc("سُبْحَانَ اللَّهِ"), 33),
                ("hamd", nfc("الحَمْدُ لِلَّهِ"), 33),
                ("takbir", nfc("اللَّهُ أَكْبَرُ"), 33),
                (
                    "tahlil",
                    nfc(
                        "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ المُلْكُ وَلَهُ الحَمْدُ"
                        " وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ"
                    ),
                    1,
                ),
            ],
        )

    def test_the_bracket_about_the_prayer_becomes_only_after(self):
        (step,) = bc.split_entry("afterPrayer", 7, "tahlil-yuhyi", AFTER_PRAYER_7, 10, tanzil())
        self.assertEqual((step.count, step.only_after), (10, ("fajr", "maghrib")))
        self.assertTrue(nfc(step.text).endswith(nfc("قَدِيرٌ")))

    def test_an_unexpected_bracket_stops_the_build(self):
        with self.assertRaises(bc.ContentError):
            bc.split_entry("afterPrayer", 7, "tahlil-yuhyi", AFTER_PRAYER_7.replace("المَغْرِبِ", "العِشَاءِ"), 10, tanzil())
        with self.assertRaises(bc.ContentError):
            bc.split_entry("morning", 20, "x", "سُبْحَانَ اللَّهِ (ثَلَاثًا)", 1, tanzil())

    def test_an_untouched_entry_keeps_its_exact_code_points(self):
        raw = "اللَّهُمَّ بِكَ أَصْبَحْنَا"
        (step,) = bc.split_entry("morning", 5, "bika", raw, 1, tanzil())
        self.assertEqual([ord(c) for c in step.text], [ord(c) for c in raw])


class Sources(unittest.TestCase):
    RAW = "من قالها كذا. أحمد 4/ 337 والنسائي في عمل اليوم والليلة برقم 4 وابن السني برقم 68 وحسنه ابن باز"

    def test_english_uses_the_collection_names(self):
        source = bc.source_pair(("أحمد 4/ 337 والنسائي في عمل اليوم والليلة برقم 4 وابن السني برقم 68",), self.RAW)
        self.assertEqual(source["ar"], "أحمد 4/ 337 والنسائي في عمل اليوم والليلة برقم 4 وابن السني برقم 68")
        self.assertEqual(source["en"], "Ahmad, an-Nasa’i (Amal al-Yawm wal-Laylah), Ibn as-Sunni")

    def test_an_unknown_collection_stops_the_build(self):
        for unknown in ("الدارمي 1/ 2", "أحمد 4/ 337 والدارمي 1/ 2", "وأبو موقوف 4/ 321", "أحمد 4/ 337 وحسنه ابن باز"):
            with self.subTest(unknown), self.assertRaisesRegex(bc.ContentError, "unknown source"):
                bc.source_pair((unknown,), unknown)

    def test_a_citation_that_is_not_in_the_book_stops_the_build(self):
        with self.assertRaisesRegex(bc.ContentError, "not in the book"):
            bc.source_pair(("أحمد 4/ 338",), self.RAW)


class SecondCopy(unittest.TestCase):
    def test_equal_words_in_another_spelling_style_do_not_count(self):
        result = bc.compare("لَا إِلَهَ إِلَّا هُوَ، وَالحَمْدُ", "لاَ إِلَهَ إِلاَّ هُوَ وَالْحَمْدُ")
        self.assertFalse(result.letters or result.conflicts or result.missing_here)

    def test_the_place_of_the_tanween_does_not_count(self):
        for ours, theirs in (("عِلْمًا", "عِلْماً"), ("رَبًّا", "رَبَّاً")):
            with self.subTest(ours):
                self.assertEqual(bc.compare(ours, theirs), bc.Comparison())

    def test_a_different_letter_is_reported(self):
        result = bc.compare("خَيْرَ مَا بَعْدَهُ", "خَيْرَ مَا بَعْدَهَا")
        self.assertEqual([(nfc(a), nfc(b)) for a, b in result.letters], [(nfc("بَعْدَهُ"), nfc("بَعْدَهَا"))])

    def test_marks_are_sorted_by_which_copy_has_them(self):
        conflict = bc.compare("وَشِرْكِهِ", "وَشَرَكِهِ")
        self.assertEqual(len(conflict.conflicts), 1)
        self.assertIn("الشين", conflict.conflicts[0][2])
        self.assertIn("الراء: عندنا سكون، وفي الثانية فتحة", conflict.conflicts[0][2])
        self.assertEqual(len(bc.compare("عَبْدُك", "عَبْدُكَ").missing_here), 1)
        self.assertEqual(len(bc.compare("أَمْسَيْنَا", "أمسينا").missing_there), 1)

    def test_a_missing_word_is_reported(self):
        self.assertEqual(len(bc.compare("سُبْحَانَ اللَّهِ وَبِحَمْدِهِ", "سُبْحَانَ اللَّهِ").letters), 1)


class QuranPages(unittest.TestCase):
    def test_the_sentinel_after_the_last_page_is_dropped(self):
        rows = ", ".join(["[1, 1]"] * 603 + ["[112, 1]", "[115, 1]"])
        names = ",\n".join(["[0, 7, 5, 1, 'ا', \"A'a\", 'x', 'Meccan']"] * 114)
        source = f"QuranData.Sura = [\n// [start]\n[],\n{names}\n];\nQuranData.Page = [\n// [sura, aya]\n[],\n{rows}\n];"
        surahs, pages = bc.parse_quran_data(source)
        self.assertEqual((len(surahs), len(pages), pages[-1]), (114, 604, 112))
        self.assertEqual(surahs[0], {"ar": "ا", "en": "A'a"})


@unittest.skipUnless(INPUTS, "set WORSHIP_INPUTS to the folder with asellam/, seen/ and tanzil/")
class WholeBuild(unittest.TestCase):
    def build(self, seed):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        out = Path(folder.name)
        root = Path(INPUTS or "")
        subprocess.run(
            [
                sys.executable, str(REPO / "tools/worship/build_content.py"),
                f"--hisn={root / 'asellam/hisn.json'}", f"--second={root / 'seen/ar.json'}",
                f"--quran={root / 'tanzil/quran-simple.txt'}", f"--quran-data={root / 'tanzil/quran-data.js'}",
                f"--out={out}",
            ],
            check=True, env={**os.environ, "PYTHONHASHSEED": seed}, capture_output=True,
        )
        return {str(p.relative_to(out)): p.read_bytes() for p in sorted(out.rglob("*")) if p.is_file()}

    def test_two_runs_give_identical_files_and_match_the_repository(self):
        first, second = self.build("1"), self.build("2")
        self.assertEqual(len(first), 3)
        self.assertEqual(first, second)
        for path, data in first.items():
            self.assertEqual((REPO / path).read_bytes(), data, path)

    def test_the_sets_have_the_planned_sizes(self):
        path = "Packages/SakinaKit/Sources/SakinaKit/Resources/adhkar.json"
        sets = json.loads(self.build("1")[path])["sets"]
        self.assertEqual({k: len(v) for k, v in sets.items()}, {"morning": 26, "evening": 24, "afterPrayer": 14})


if __name__ == "__main__":
    unittest.main()
