#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""语义联想小表生成器的离线单测（Task 10）。

不依赖 33MB 词库：根选择与后缀收集全用纯函数夹具；唯一的集成点是
`data/generated/fallback.opid`（35 条，文件缺失则跳过）。

运行：
    python3 scripts/tests/test_gen_assoc_table.py -v
    # 或
    python3 -m unittest discover -s scripts/tests -v
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
ROOT = SCRIPTS.parent
sys.path.insert(0, str(SCRIPTS))

import gen_assoc_table as g  # noqa: E402

FALLBACK = ROOT / "data" / "generated" / "fallback.opid"


class RootSelectionTest(unittest.TestCase):
    def test_roots_are_2_3_cjk_ranked_by_phrase_occurrences(self):
        words = {
            "今天": 800, "中国": 800, "中国人": 700, "回家": 600,
            "下午": 600, "声音": 600, "政策": 600, "的": 1,
        }
        phrases = ["今天回家", "今天下午", "中国声音", "中国政策"]
        roots = g.select_roots(words, phrases, roots=2)
        self.assertEqual(roots, ["中国", "今天"])  # 同次数按字节序


class LoadPhrasesTest(unittest.TestCase):
    def test_takes_first_column_and_skips_non_cjk(self):
        import tempfile

        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "p.tsv"
            path.write_text(
                "今天回家\tjintianhuijia\t100\nabc\tx\t1\n\tx\t1\n好的\thao\t1\n",
                encoding="utf-8",
            )
            phrases, skipped = g.load_phrases(path)
        self.assertEqual(phrases, ["今天回家", "好的"])
        self.assertEqual(skipped, 2, "非 CJK 与空首列各计一次")

    def test_min_order_skips_tail_place_terms(self):
        import tempfile

        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "p.tsv"
            path.write_text(
                "传播中国声音\tbozhongguoshengyin\t600000\n"
                "潮州市潮安区\tchaozhoushichaoanqu\t5000\n",
                encoding="utf-8",
            )
            phrases, skipped = g.load_phrases(path, min_order=500_000)
        self.assertEqual(phrases, ["传播中国声音"])
        self.assertEqual(skipped, 1)


class CollectRowsTest(unittest.TestCase):
    def test_suffixes_skip_particles_and_dictionary_leaves(self):
        rows = g.collect_rows(
            roots=["今天"],
            words={"今天": 900, "今天回家": 600, "回家": 500, "下午": 700, "了": 50, "的": 50},
            phrases=["今天回家", "今天了", "今天的", "今天下午"],
            cap=3,
        )
        pairs = [(r.root, r.suffix) for r in rows]
        self.assertNotIn(("今天", "了"), pairs)
        self.assertNotIn(("今天", "的"), pairs)
        # 今天回家 已是词库词 → 前缀索引负责，不写入语义表
        self.assertNotIn(("今天", "回家"), pairs)
        self.assertIn(("今天", "下午"), pairs)

    def test_output_is_sorted_and_unique(self):
        rows = g.collect_rows(
            roots=["今天", "中国"],
            words={"今天": 900, "中国": 800, "下午": 700, "政策": 600},
            phrases=["今天下午", "中国政策"],
            cap=3,
        )
        lines = g.format_rows(rows)
        self.assertEqual(lines, sorted(lines))
        pairs = [tuple(line.split("\t")[:2]) for line in lines]
        self.assertEqual(len(pairs), len(set(pairs)), "root+suffix 不得重复")

    def test_rank_is_occurrence_count_and_min_count_filters_noise(self):
        rows = g.collect_rows(
            roots=["今天"],
            words={"今天": 900, "下午": 700, "下午茶": 800, "回家": 500},
            phrases=["今天下午茶", "今天下午茶", "今天下午茶", "今天回家"],
            cap=4,
            min_count=2,
        )
        self.assertEqual(
            [(r.suffix, r.rank) for r in rows],
            [("下午茶", 3)],
            "最长词边界取整词后缀；只出现一次的噪声后缀按 min_count 过滤",
        )

    def test_boundary_alignment_rejects_mid_word_fragments_and_numerals(self):
        words = {
            "潮州": 900, "潮州市": 800, "潮安区": 700, "潮": 100,
            "长时间": 900, "时间": 800, "加班": 700,
            "一一": 900, "一年": 700, "市人": 900,
            "市人民医院": 700, "人民医院": 700,
        }
        phrases = ["潮州市潮安区", "长时间加班", "一一一一年", "市人民医院"]
        pairs = list(g.phrase_associations(words, "潮州市潮安区"))
        self.assertNotIn(("潮州", "市潮安"), pairs)
        self.assertNotIn(("潮州", "市潮"), pairs)
        good = list(g.phrase_associations(words, "长时间加班"))
        self.assertIn(("时间", "加班"), good)
        self.assertEqual(list(g.phrase_associations(words, "一一一一年")), [])
        pairs = list(g.phrase_associations(words, "市人民医院"))
        self.assertNotIn(("市人", "民医"), pairs)
        rows = g.collect_rows(["潮州", "市人", "时间"], words, phrases, cap=4)
        self.assertFalse(any(r.root == "潮州" for r in rows))
        self.assertFalse(any(r.root == "市人" for r in rows))
        self.assertTrue(any(r.root == "时间" and r.suffix == "加班" for r in rows))


class GeneratedTableQualityTest(unittest.TestCase):
    def test_committed_assoc_tables_have_no_known_noise_and_positive_ranks(self):
        luna = ROOT / "data" / "generated" / "luna.assoc.tsv"
        trad = ROOT / "data" / "generated" / "trad.assoc.tsv"
        if not luna.is_file() or not trad.is_file():
            self.skipTest("assoc tables not present")
        for path in (luna, trad):
            rows = [line.split("\t") for line in path.read_text().splitlines() if line.strip()]
            self.assertTrue(rows)
            self.assertTrue(all(int(r[2]) > 0 for r in rows), f"{path.name} has rank=0 rows")
        lrows = [line.split("\t") for line in luna.read_text().splitlines() if line.strip()]
        pairs = {(r[0], r[1]) for r in lrows}
        for bad in [("市人", "民医"), ("潮州", "市潮安"), ("一一", "一年"), ("林场", "虚拟生活")]:
            self.assertNotIn(bad, pairs)
        self.assertTrue(any(r[0] == "今天" for r in lrows))

class ReadOpidTest(unittest.TestCase):
    def test_reads_entries_and_ignores_tail(self):
        if not FALLBACK.is_file():
            self.skipTest(f"缺 {FALLBACK}")
        rows = g.read_opid(FALLBACK)
        self.assertEqual(len(rows), 35)


if __name__ == "__main__":
    unittest.main()
