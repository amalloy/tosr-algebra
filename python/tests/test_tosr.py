"""Exhaustive tests for the relay algebra laws and the homebrew TOSR system."""

from __future__ import annotations

import unittest

from itertools import combinations

from tosr.algebra import (
    CLUELESS,
    IMPOSSIBLE,
    INVALID_RANGE,
    RelayIndex,
    Suit,
    UNIVERSE,
    UNLIMITED,
    at_least,
    at_most,
    combine,
    deny,
    either,
    exactly,
    format_shape,
    has_range,
    parse_bid,
    tighten,
)
from tosr.system import TOSR_SYSTEM


def _bids(seq: str):
    return tuple(parse_bid(tok) for tok in seq.replace("-", " ").split())


class TestAlgebraLaws(unittest.TestCase):
    """Verify every law sketched in `algebra.txt`."""

    def test_universe_size(self) -> None:
        # C(13 + 3, 3) = C(16, 3) = 560
        self.assertEqual(len(UNIVERSE), 560)

    def test_knowledge_laws(self) -> None:
        a = has_range(at_least(5), Suit.SPADES)
        b = has_range(at_most(2), Suit.HEARTS)
        c = has_range(exactly(3), Suit.DIAMONDS)

        # commutative
        self.assertEqual(combine(a, b).shapes, combine(b, a).shapes)
        # associative
        self.assertEqual(
            combine(combine(a, b), c).shapes,
            combine(a, combine(b, c)).shapes,
        )
        # identity (clueless)
        self.assertEqual(combine(a, CLUELESS).shapes, a.shapes)
        # absorbing (impossible)
        self.assertEqual(combine(a, IMPOSSIBLE).shapes, IMPOSSIBLE.shapes)
        # idempotent (redundant)
        self.assertEqual(combine(a, a).shapes, a.shapes)
        # negation complements
        self.assertEqual(combine(a, deny(a)).shapes, IMPOSSIBLE.shapes)
        self.assertEqual(either(a, deny(a)).shapes, CLUELESS.shapes)
        self.assertEqual(deny(deny(a)).shapes, a.shapes)

    def test_range_laws(self) -> None:
        samples = [UNLIMITED, INVALID_RANGE, exactly(3), exactly(5), at_least(4), at_most(4)]
        for r in samples:
            self.assertEqual(tighten(r, r), r)
            self.assertEqual(tighten(r, INVALID_RANGE), INVALID_RANGE)
            self.assertEqual(tighten(r, UNLIMITED), r)
            for s in samples:
                self.assertEqual(tighten(r, s), tighten(s, r))
                for t in samples:
                    self.assertEqual(tighten(r, tighten(s, t)), tighten(tighten(r, s), t))

        self.assertEqual(tighten(exactly(3), exactly(4)), INVALID_RANGE)
        self.assertEqual(tighten(at_least(5), at_most(4)), INVALID_RANGE)
        self.assertEqual(tighten(at_least(5), at_least(3)), at_least(5))
        self.assertEqual(tighten(at_most(2), at_most(4)), at_most(2))
        self.assertEqual(tighten(exactly(5), at_least(4)), exactly(5))
        self.assertEqual(tighten(exactly(3), at_least(4)), INVALID_RANGE)
        self.assertEqual(tighten(exactly(3), at_most(4)), exactly(3))
        self.assertEqual(tighten(exactly(5), at_most(4)), INVALID_RANGE)
        self.assertEqual(tighten(at_least(4), at_most(4)), exactly(4))

    def test_has_range_laws(self) -> None:
        for s in Suit:
            self.assertEqual(has_range(INVALID_RANGE, s).shapes, IMPOSSIBLE.shapes)
            self.assertEqual(has_range(UNLIMITED, s).shapes, CLUELESS.shapes)
            r1, r2 = at_least(4), at_most(6)
            self.assertEqual(
                combine(has_range(r1, s), has_range(r2, s)).shapes,
                has_range(tighten(r1, r2), s).shapes,
            )


class TestTosrSystem(unittest.TestCase):
    """Exhaustive coverage, disjointness, and example-auction checks for TOSR."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.index = RelayIndex.build(TOSR_SYSTEM)

    def test_no_overlapping_shapes(self) -> None:
        overlaps = self.index.overlapping_shapes()
        if overlaps:
            details = "\n".join(
                f"  {format_shape(sh)}: {[o.format_auction() for o in lst]}"
                for sh, lst in sorted(overlaps.items())[:20]
            )
            self.fail(f"Found {len(overlaps)} overlapping shapes:\n{details}")

    def test_unrepresentable_are_only_8plus_12plus_and_7411(self) -> None:
        unrep = self.index.unrepresentable_shapes()
        unexpected = [
            sh for sh in unrep
            if max(sh) < 8
            and max (x + y for (x, y) in combinations(sh, 2)) < 12
            and sorted(sh, reverse=True) not in ([7, 4, 1, 1], [7, 6, 0, 0])
        ]
        if unexpected:
            sample = ", ".join(format_shape(sh) for sh in sorted(unexpected)[:30])
            self.fail(f"Found {len(unexpected)} unexpectedly uncovered shapes: {sample}")

    def test_only_7321_outcomes_are_ambiguous(self) -> None:
        amb = self.index.ambiguous_outcomes()
        for o in amb:
            patterns = {tuple(sorted(sh, reverse=True)) for sh in o.shapes}
            self.assertEqual(
                patterns,
                {(7, 3, 2, 1)},
                f"Unexpected ambiguous outcome: {o.format_auction()} -> {o.shapes}",
            )
        # 4 suits * 3 shortage positions = 12 ambiguous 7(32)1 outcomes
        self.assertEqual(len(amb), 12)

    def test_examples_from_michael_writeup(self) -> None:
        # 1-suiters (page 3)
        cases = [
            ((5, 2, 3, 3), "1C-1H-1S-2S-2NT-3D"),
            ((5, 3, 2, 3), "1C-1H-1S-2NT-3C-3D"),
            ((5, 3, 3, 2), "1C-1H-1S-3D"),
            ((2, 5, 3, 3), "1C-1NT-2C-2S-2NT-3D"),
            ((3, 5, 2, 3), "1C-1NT-2C-2NT-3C-3D"),
            ((3, 5, 3, 2), "1C-1NT-2C-3D"),
            ((6, 1, 3, 3), "1C-1H-1S-2S-2NT-3H"),
            ((6, 3, 1, 3), "1C-1H-1S-2NT-3C-3H"),
            ((6, 3, 3, 1), "1C-1H-1S-3H"),
            ((6, 2, 2, 3), "1C-1H-1S-3C-3D-3H"),
            ((6, 2, 3, 2), "1C-1H-1S-3C-3D-3S"),
            ((6, 3, 2, 2), "1C-1H-1S-3C-3D-3NT"),
            # Balanced (pages 5-7)
            ((2, 4, 4, 3), "1C-1S-1NT-2D-2H-2NT"),
            ((2, 3, 4, 4), "1C-1S-1NT-2H-2S-2NT"),
            ((2, 4, 3, 4), "1C-1S-1NT-2NT"),
            ((4, 3, 4, 2), "1C-1S-1NT-3C"),
            ((3, 4, 2, 4), "1C-1S-1NT-3D"),
            ((4, 2, 4, 3), "1C-1S-1NT-3H"),
            ((3, 3, 3, 4), "1C-1S-1NT-2D-2H-2S-2NT-3C"),
            ((3, 3, 4, 3), "1C-1S-1NT-2D-2H-2S-2NT-3D"),
            ((3, 4, 3, 3), "1C-1S-1NT-2S-2NT-3C"),
            ((4, 3, 3, 3), "1C-1S-1NT-2S-2NT-3D"),
            # 2-suiters (page 8)
            ((4, 5, 1, 3), "1C-1H-1S-1NT-2C-2H-2S-2NT-3C-3D"),
            ((4, 5, 3, 1), "1C-1H-1S-1NT-2C-2H-2S-3D"),
            ((5, 4, 1, 3), "1C-1H-1S-1NT-2C-2NT-3C-3D"),
            # Note: Michael's email omitted `-2C-` by typo on this line; true relay auction includes 2C!
            ((5, 4, 3, 1), "1C-1H-1S-1NT-2C-3D"),
            # 3-suiters (pages 8-9)
            ((4, 4, 4, 1), "1C-1H-1S-1NT-2C-2D-2H-2NT"),
            ((4, 4, 5, 0), "1C-1H-1S-1NT-2C-2D-2H-3C"),
            ((4, 5, 4, 0), "1C-1H-1S-1NT-2C-2D-2H-3D"),
            ((5, 4, 4, 0), "1C-1H-1S-1NT-2C-2D-2H-3H"),
            ((4, 4, 1, 4), "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3C"),
            ((4, 4, 0, 5), "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3D"),
            ((4, 5, 0, 4), "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3H"),
            ((5, 4, 0, 4), "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3S"),
        ]
        for shape, expected_auction in cases:
            with self.subTest(shape=shape, expected=expected_auction):
                res = self.index.encode(shape)
                self.assertEqual(len(res), 1, f"{shape} got {res}")
                self.assertEqual(res[0].bids, _bids(expected_auction))
                dec = self.index.decode(_bids(expected_auction))
                self.assertIsNotNone(dec)
                self.assertIn(shape, dec.shapes)


if __name__ == "__main__":
    unittest.main()
