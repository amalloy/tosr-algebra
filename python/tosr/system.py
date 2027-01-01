"""Alan & Michael's homebrew TOSR positive responses to a strong 1♣ opening.

Encoded directly from `michael-tosr-writerup.pdf` using the relay algebra in
`tosr.algebra`. Only positive responses (non-1♦) to an uncontested 1♣ opening
are in scope.

Key parameterized sub-trees reused across the whole system:
- `one_suiter_tree`     : 1-suiter (5+ in one suit, no other 4-card suit)
- `two_suiter_shape_tree`: non-long-legged 2-suiter (5+/4, normal or reverser)
- `long_legged_tree`    : 5+/5+ 2-suiter
- `three_suiter_tree`   : 4441 or 5440 (both majors or both minors)
- `balanced_tree`       : CRASH 4432 and 4333
"""

from __future__ import annotations

from tosr.algebra import (
    Context,
    Knowledge,
    RelayNode,
    SUITS_HIGH_TO_LOW,
    Suit,
    from_pred,
    options,
    shape_len,
    tell,
    then,
    zoom_to,
)


# ---------------------------------------------------------------------------
# Hand-shape predicates parameterized by Context
# ---------------------------------------------------------------------------


def _unshown_lengths(sh, ctx: Context) -> tuple[int, ...]:
    return tuple(shape_len(sh, s) for s in ctx.unshown)


def _is_balanced_shape(sh) -> bool:
    return sorted(sh, reverse=True) in ([4, 4, 3, 2], [4, 3, 3, 3])


def _is_3suited_shape(sh) -> bool:
    return sorted(sh, reverse=True) in ([4, 4, 4, 1], [5, 4, 4, 0])


def _is_1suited_with(sh, suit: Suit) -> bool:
    """5+ in `suit` (up to 7; 8+ excluded per system notes), no other 4-card suit."""
    l = shape_len(sh, suit)
    if not (5 <= l <= 7):
        return False
    return all(shape_len(sh, s) <= 3 for s in Suit if s != suit)


def _is_2suited_pair(sh, s1: Suit, s2: Suit) -> bool:
    """Two suits `s1, s2` with 5-4 or better, neither >= 8, no other 4-card suit.

    Explicitly excludes 7411 (per page 9 of Michael's writeup: 7411 cannot be
    shown in this structure).
    """
    l1, l2 = shape_len(sh, s1), shape_len(sh, s2)
    if l1 >= 8 or l2 >= 8:
        return False
    if max(l1, l2) < 5 or min(l1, l2) < 4:
        return False
    if any(shape_len(sh, s) >= 4 for s in Suit if s not in (s1, s2)):
        return False
    if sorted(sh, reverse=True) == [7, 4, 1, 1]:
        return False
    return True


def _is_both_majors_3suiter(sh) -> bool:
    """4441 or 5440 where both majors are 4+ (minor shortage)."""
    if not _is_3suited_shape(sh):
        return False
    return shape_len(sh, Suit.SPADES) >= 4 and shape_len(sh, Suit.HEARTS) >= 4


def _is_both_minors_3suiter(sh) -> bool:
    """4441 or 5440 where both minors are 4+ (major shortage)."""
    if not _is_3suited_shape(sh):
        return False
    return shape_len(sh, Suit.DIAMONDS) >= 4 and shape_len(sh, Suit.CLUBS) >= 4


def _is_reverser(sh, high_suit: Suit, low_suit: Suit) -> bool:
    """5+ in `low_suit` and exactly 4 in `high_suit`."""
    return (
        _is_2suited_pair(sh, high_suit, low_suit)
        and shape_len(sh, high_suit) == 4
        and shape_len(sh, low_suit) >= 5
    )


def _is_normal_2suiter(sh, high_suit: Suit, low_suit: Suit) -> bool:
    """5+ in `high_suit` and exactly 4 in `low_suit`."""
    return (
        _is_2suited_pair(sh, high_suit, low_suit)
        and shape_len(sh, high_suit) >= 5
        and shape_len(sh, low_suit) == 4
    )


def _is_long_legged(sh, s1: Suit, s2: Suit) -> bool:
    """5+ in both `s1` and `s2`."""
    return (
        _is_2suited_pair(sh, s1, s2)
        and shape_len(sh, s1) >= 5
        and shape_len(sh, s2) >= 5
    )


def _exact_unshown_len(ctx: Context, idx: int, length: int) -> Knowledge:
    """Predicate that the `idx`-th unshown suit (high-to-low) has length `length`."""
    target = ctx.unshown[idx]
    return from_pred(lambda sh: shape_len(sh, target) == length)


def _one_suiter_pattern(primary_len: int, short_idx: int, label_desc: str) -> RelayNode:
    """Leaf for 1-suiter exact pattern given `short_idx` in (0=high, 1=mid, 2=low)."""

    def _pred(ctx: Context) -> Knowledge:
        p = ctx.shown[0]
        un = ctx.unshown
        short_s = un[short_idx]
        if primary_len == 5:
            # 5332: shortage is the 2
            return from_pred(
                lambda sh: shape_len(sh, p) == 5
                and shape_len(sh, short_s) == 2
                and all(shape_len(sh, s) == 3 for s in un if s != short_s)
            )
        if primary_len == 6:
            # 6331: shortage is the 1
            return from_pred(
                lambda sh: shape_len(sh, p) == 6
                and shape_len(sh, short_s) == 1
                and all(shape_len(sh, s) == 3 for s in un if s != short_s)
            )
        if primary_len == 70:
            # 7330: shortage is the 0
            return from_pred(
                lambda sh: shape_len(sh, p) == 7
                and shape_len(sh, short_s) == 0
                and all(shape_len(sh, s) == 3 for s in un if s != short_s)
            )
        if primary_len == 71:
            # 7321 / 7231: shortage is the 1; remaining two suits are {3, 2} (unresolved!)
            return from_pred(
                lambda sh: shape_len(sh, p) == 7
                and shape_len(sh, short_s) == 1
                and sorted(shape_len(sh, s) for s in un if s != short_s) == [2, 3]
            )
        raise ValueError(primary_len)

    return tell(
        label_desc,
        _pred,
        note=("Ambiguous 3-2 vs 2-3 in remaining suits" if primary_len == 71 else ""),
        is_zoom_controls=(primary_len == 70),
    )


def _one_suiter_exact_shapes(short_idx: int) -> RelayNode:
    """3D=5332, 3H=6331, 3S=7(32)1, 3NT+=7330 (zooms controls)."""
    return options(
        _one_suiter_pattern(5, short_idx, "5332"),
        _one_suiter_pattern(6, short_idx, "6331"),
        _one_suiter_pattern(71, short_idx, "7(32)1"),
        _one_suiter_pattern(70, short_idx, "7330"),
    )


def _one_suiter_6322() -> RelayNode:
    """Over 3C (even shortage = 6322), 3D relay asks 3-card suit low-mid-high."""

    def _make_6322(un_idx: int, desc: str) -> RelayNode:
        def _pred(ctx: Context) -> Knowledge:
            p = ctx.shown[0]
            un = ctx.unshown
            three_s = un[un_idx]
            return from_pred(
                lambda sh: shape_len(sh, p) == 6
                and shape_len(sh, three_s) == 3
                and all(shape_len(sh, s) == 2 for s in un if s != three_s)
            )

        return tell(desc, _pred, is_zoom_controls=(un_idx == 0))

    # Lengths are shown LOW-to-HIGH (unshown[2], unshown[1], unshown[0])
    return options(
        _make_6322(2, "6322 (low 3-card suit)"),
        _make_6322(1, "6322 (middle 3-card suit)"),
        _make_6322(0, "6322 (high 3-card suit)"),
    )


def _one_suiter_tree() -> RelayNode:
    """Parameterized 1-suiter relay starting at 2S+.

    Expects `ctx.shown == (primary_suit,)`.
    - 2S   : high shortage (0-1, or 5233) OR 7222 -> 2NT relay -> 3C=7222, 3D+=shapes
    - 2NT  : middle shortage -> 3C relay -> 3D+=shapes
    - 3C   : even shortage (6322) -> 3D relay -> 3H=low, 3S=mid, 3NT=high 3-card suit
    - 3D+  : low shortage, zooming directly to shapes
    """

    def _is_7222(ctx: Context) -> Knowledge:
        p = ctx.shown[0]
        return from_pred(
            lambda sh: shape_len(sh, p) == 7
            and all(shape_len(sh, s) == 2 for s in ctx.unshown)
        )

    def _high_short(ctx: Context) -> Knowledge:
        p = ctx.shown[0]
        un = ctx.unshown  # (high, mid, low)
        return from_pred(
            lambda sh: _is_1suited_with(sh, p)
            and (
                (
                    shape_len(sh, un[0]) < shape_len(sh, un[1])
                    and shape_len(sh, un[0]) < shape_len(sh, un[2])
                )
                or (shape_len(sh, p) == 7 and all(shape_len(sh, s) == 2 for s in un))
            )
        )

    def _mid_short(ctx: Context) -> Knowledge:
        p = ctx.shown[0]
        un = ctx.unshown
        return from_pred(
            lambda sh: _is_1suited_with(sh, p)
            and shape_len(sh, un[1]) < shape_len(sh, un[0])
            and shape_len(sh, un[1]) < shape_len(sh, un[2])
        )

    def _even_short(ctx: Context) -> Knowledge:
        p = ctx.shown[0]
        un = ctx.unshown
        return from_pred(
            lambda sh: _is_1suited_with(sh, p)
            and sorted(shape_len(sh, s) for s in un) == [2, 2, 3]
            and shape_len(sh, p) == 6
        )

    def _low_short(ctx: Context) -> Knowledge:
        p = ctx.shown[0]
        un = ctx.unshown
        return from_pred(
            lambda sh: _is_1suited_with(sh, p)
            and shape_len(sh, un[2]) < shape_len(sh, un[0])
            and shape_len(sh, un[2]) < shape_len(sh, un[1])
        )

    return zoom_to(
        options(
            then(
                tell("high shortage or 7222", _high_short, add_tags=("high_short",)),
                zoom_to(
                    tell("7222", _is_7222),
                    _one_suiter_exact_shapes(0),
                ),
            ),
            then(
                tell("middle shortage", _mid_short, add_tags=("mid_short",)),
                _one_suiter_exact_shapes(1),
            ),
            then(
                tell("even shortage (6322)", _even_short, add_tags=("even",)),
                _one_suiter_6322(),
            ),
        ),
        then(
            tell("low shortage", _low_short, add_tags=("low_short",)),
            _one_suiter_exact_shapes(2),
            skip_relay=True,
        ),
    )


# ---------------------------------------------------------------------------
# Parameterized 2-suiter trees (5+/4 and 5+/5+)
# ---------------------------------------------------------------------------


def _two_suiter_exact_shapes(short_idx: int) -> RelayNode:
    """3D=5431, 3H=6421, 3S=6430, 3NT+=7420 (for non-long-legged 2-suiter)."""

    def _pat(p_len: int, s_len: int, other_len: int, short_len: int, desc: str) -> RelayNode:
        def _pred(ctx: Context) -> Knowledge:
            primary, secondary = ctx.shown[0], ctx.shown[1]
            un = ctx.unshown  # (high, low)
            short_s = un[short_idx]
            other_s = un[1 - short_idx]
            return from_pred(
                lambda sh: shape_len(sh, primary) == p_len
                and shape_len(sh, secondary) == s_len
                and shape_len(sh, other_s) == other_len
                and shape_len(sh, short_s) == short_len
            )

        return tell(desc, _pred, is_zoom_controls=(p_len == 7))

    return options(
        _pat(5, 4, 3, 1, "5431"),
        _pat(6, 4, 2, 1, "6421"),
        _pat(6, 4, 3, 0, "6430"),
        _pat(7, 4, 2, 0, "7420"),
    )


def _two_suiter_shape_tree() -> RelayNode:
    """Parameterized non-long-legged 2-suiter tree starting at 2NT+.

    Expects `ctx.shown == (primary, secondary)` where primary is the 5+ suit
    and secondary is the 4-card suit.
    - 2NT : high shortage (0-1 in higher unshown suit) -> 3C relay -> 3D+=shapes
    - 3C  : even shortage (5422; note 7411 is excluded!)
    - 3D+ : low shortage, zooming directly to shapes
    """

    def _high_short(ctx: Context) -> Knowledge:
        p, sec = ctx.shown[0], ctx.shown[1]
        un = ctx.unshown
        return from_pred(
            lambda sh: shape_len(sh, p) >= 5
            and shape_len(sh, sec) == 4
            and shape_len(sh, un[0]) <= 1
            and sorted(sh, reverse=True) != [7, 4, 1, 1]
        )

    def _even_5422(ctx: Context) -> Knowledge:
        p, sec = ctx.shown[0], ctx.shown[1]
        un = ctx.unshown
        return from_pred(
            lambda sh: shape_len(sh, p) == 5
            and shape_len(sh, sec) == 4
            and shape_len(sh, un[0]) == 2
            and shape_len(sh, un[1]) == 2
        )

    def _low_short(ctx: Context) -> Knowledge:
        p, sec = ctx.shown[0], ctx.shown[1]
        un = ctx.unshown
        return from_pred(
            lambda sh: shape_len(sh, p) >= 5
            and shape_len(sh, sec) == 4
            and shape_len(sh, un[1]) <= 1
            and sorted(sh, reverse=True) != [7, 4, 1, 1]
        )

    return zoom_to(
        options(
            then(
                tell("high shortage", _high_short, add_tags=("high_short",)),
                _two_suiter_exact_shapes(0),
            ),
            tell("even shortage (5422)", _even_5422, add_tags=("even",)),
        ),
        then(
            tell("low shortage", _low_short, add_tags=("low_short",)),
            _two_suiter_exact_shapes(1),
            skip_relay=True,
        ),
    )


def _long_legged_exact_shapes(short_idx: int) -> RelayNode:
    """Exact shapes for 5+/5+ hands after shortness (high or low) is known.

    We show high shortage first, and high length last, so that if you have
    to go as far as 6=5=0=2 it's more likely you have a major and wanted to
    bypass 3nt anyway.

    - Step 0: 5521
    - Step 1: 5530
    - Step 2: 5620 (lower suit 6)
    - Step 3: 6520 (higher suit 6)
    """

    def _pat(hi_len: int, lo_len: int, other_len: int, short_len: int, desc: str) -> RelayNode:
        def _pred(ctx: Context) -> Knowledge:
            s1, s2 = ctx.shown[0], ctx.shown[1]
            hi_s, lo_s = (s1, s2) if s1 > s2 else (s2, s1)
            un = ctx.unshown
            short_s = un[short_idx]
            other_s = un[1 - short_idx]
            return from_pred(
                lambda sh: shape_len(sh, hi_s) == hi_len
                and shape_len(sh, lo_s) == lo_len
                and shape_len(sh, other_s) == other_len
                and shape_len(sh, short_s) == short_len
            )

        return tell(desc, _pred, is_zoom_controls=(hi_len == 5 and lo_len == 7))

    return options(
        _pat(5, 5, 2, 1, "5521"),
        _pat(5, 5, 3, 0, "5530"),
        _pat(5, 6, 2, 0, "5620 (lower suit 6)"),
        _pat(6, 5, 2, 0, "6520 (higher suit 6)"),
    )


def _long_legged_tree() -> RelayNode:
    """Parameterized 5+/5+ relay (starts after 2S, opener relays 2NT).

    - 3C  : high shortage (0-1 in higher unshown suit) -> 3D relay -> shapes
    - 3D  : 1-1 in unshown suits -> 3H relay -> 3S=6511, 3NT+=5611 (zooms controls)
    - 3H+ : low shortage, zooming directly to shapes
    """

    def _high_short(ctx: Context) -> Knowledge:
        s1, s2 = ctx.shown[0], ctx.shown[1]
        un = ctx.unshown
        return from_pred(
            lambda sh: _is_long_legged(sh, s1, s2)
            and shape_len(sh, un[0]) <= 1
            and not (shape_len(sh, un[0]) == 1 and shape_len(sh, un[1]) == 1)
        )

    def _even_11(ctx: Context) -> Knowledge:
        s1, s2 = ctx.shown[0], ctx.shown[1]
        un = ctx.unshown
        return from_pred(
            lambda sh: _is_long_legged(sh, s1, s2)
            and shape_len(sh, un[0]) == 1
            and shape_len(sh, un[1]) == 1
        )

    def _low_short(ctx: Context) -> Knowledge:
        s1, s2 = ctx.shown[0], ctx.shown[1]
        un = ctx.unshown
        return from_pred(
            lambda sh: _is_long_legged(sh, s1, s2)
            and shape_len(sh, un[1]) <= 1
            and not (shape_len(sh, un[0]) == 1 and shape_len(sh, un[1]) == 1)
        )

    def _6511(hi_longer: bool, desc: str) -> RelayNode:
        def _pred(ctx: Context) -> Knowledge:
            s1, s2 = ctx.shown[0], ctx.shown[1]
            hi_s, lo_s = (s1, s2) if s1 > s2 else (s2, s1)
            un = ctx.unshown
            hi_l, lo_l = (6, 5) if hi_longer else (5, 6)
            return from_pred(
                lambda sh: shape_len(sh, hi_s) == hi_l
                and shape_len(sh, lo_s) == lo_l
                and shape_len(sh, un[0]) == 1
                and shape_len(sh, un[1]) == 1
            )

        return tell(desc, _pred, is_zoom_controls=(not hi_longer))

    return zoom_to(
        options(
            then(
                tell("high shortage (0-1)", _high_short, add_tags=("high_short",)),
                _long_legged_exact_shapes(0),
            ),
            then(
                tell("1-1 in unshown suits", _even_11, add_tags=("even",)),
                options(
                    _6511(True, "6511 (higher suit 6)"),
                    _6511(False, "5611 (lower suit 6)"),
                ),
            ),
        ),
        then(
            tell("low shortage (0-1)", _low_short, add_tags=("low_short",)),
            _long_legged_exact_shapes(1),
            skip_relay=True,
        ),
    )


def _two_suiter_type_tree(hi: Suit, lo: Suit) -> RelayNode:
    """After showing two suits (hi, lo) where reverser (2H) is still possible."""
    return zoom_to(
        options(
            then(
                tell(
                    f"reverser (5+{lo}, 4{hi})",
                    from_pred(lambda sh: _is_reverser(sh, hi, lo)),
                    shown=(lo, hi),
                    add_tags=("2-suiter", "reverser"),
                ),
                _two_suiter_shape_tree(),
            ),
            then(
                tell(
                    f"long-legged (5+{hi}, 5+{lo})",
                    from_pred(lambda sh: _is_long_legged(sh, hi, lo)),
                    shown=(hi, lo),
                    add_tags=("2-suiter", "long_legged"),
                ),
                _long_legged_tree(),
            ),
        ),
        then(
            tell(
                f"normal (5+{hi}, 4{lo})",
                from_pred(lambda sh: _is_normal_2suiter(sh, hi, lo)),
                shown=(hi, lo),
                add_tags=("2-suiter", "normal"),
            ),
            _two_suiter_shape_tree(),
            skip_relay=True,
        ),
    )


def _two_suiter_no_reverser_tree(hi: Suit, lo: Suit) -> RelayNode:
    """After showing a major + clubs (2D), where reverser already jumped to 2H."""
    return zoom_to(
        then(
            tell(
                f"long-legged (5+{hi}, 5+{lo})",
                from_pred(lambda sh: _is_long_legged(sh, hi, lo)),
                shown=(hi, lo),
                add_tags=("2-suiter", "long_legged"),
            ),
            _long_legged_tree(),
        ),
        then(
            tell(
                f"normal (5+{hi}, 4{lo})",
                from_pred(lambda sh: _is_normal_2suiter(sh, hi, lo)),
                shown=(hi, lo),
                add_tags=("2-suiter", "normal"),
            ),
            _two_suiter_shape_tree(),
            skip_relay=True,
        ),
    )


# ---------------------------------------------------------------------------
# Parameterized 3-suiter tree (4441 and 5440)
# ---------------------------------------------------------------------------


def _three_suiter_exact_shapes(short_idx: int) -> RelayNode:
    """High length last:

    - Step 0: 4441
    - Step 1: 4450 (low length)
    - Step 2: 4540 (middle length)
    - Step 3+: 5440 (high length)."""

    def _4441(ctx: Context) -> Knowledge:
        short_s = ctx.unshown[short_idx]
        return from_pred(
            lambda sh: shape_len(sh, short_s) == 1
            and all(shape_len(sh, s) == 4 for s in Suit if s != short_s)
        )

    def _5440(long_kind: str, desc: str) -> RelayNode:
        def _pred(ctx: Context) -> Knowledge:
            short_s = ctx.unshown[short_idx]
            long_suits = tuple(suit for suit in SUITS_HIGH_TO_LOW if suit != short_s)
            if long_kind == "high":
                long_s = long_suits[0]
            elif long_kind == "middle":
                long_s = long_suits[1]
            elif long_kind == "low":
                long_s = long_suits[2]
            else:
                raise ValueError("Unknown long suit type " + long_kind)
            return from_pred(
                lambda sh: shape_len(sh, short_s) == 0
                and shape_len(sh, long_s) == 5
                and all(shape_len(sh, s) == 4 for s in Suit if s not in (short_s, long_s))
            )

        return tell(desc, _pred, is_zoom_controls=(long_kind == "hi_shown"))

    return options(
        tell("4441", _4441),
        _5440("low", "5440 (lowest suit 5)"),
        _5440("middle", "5440 (middle suit 5)"),
        _5440("high", "5440 (highest suit 5)"),
    )


def _three_suiter_tree() -> RelayNode:
    """Parameterized 3-suiter relay (expects `ctx.shown = (hi_4, lo_4)`)."""

    def _high_short(ctx: Context) -> Knowledge:
        un = ctx.unshown
        return from_pred(
            lambda sh: _is_3suited_shape(sh)
            and shape_len(sh, un[0]) <= 1
            and all(shape_len(sh, s) >= 4 for s in ctx.shown)
        )

    def _low_short(ctx: Context) -> Knowledge:
        un = ctx.unshown
        return from_pred(
            lambda sh: _is_3suited_shape(sh)
            and shape_len(sh, un[1]) <= 1
            and all(shape_len(sh, s) >= 4 for s in ctx.shown)
        )

    return zoom_to(
        then(
            tell("high shortage (0-1)", _high_short, add_tags=("high_short",)),
            _three_suiter_exact_shapes(0),
        ),
        then(
            tell("low shortage (0-1)", _low_short, add_tags=("low_short",)),
            _three_suiter_exact_shapes(1),
            skip_relay=True,
        ),
    )


# ---------------------------------------------------------------------------
# Balanced tree (CRASH 4432 + 4333)
# ---------------------------------------------------------------------------


def _is_4432_same_color(sh) -> bool:
    """4432 with 4-4 in same color (S+C or H+D)."""
    if sorted(sh, reverse=True) != [4, 4, 3, 2]:
        return False
    return (
        (shape_len(sh, Suit.SPADES) == 4 and shape_len(sh, Suit.CLUBS) == 4)
        or (shape_len(sh, Suit.HEARTS) == 4 and shape_len(sh, Suit.DIAMONDS) == 4)
    )


def _is_4432_same_rank(sh) -> bool:
    """4432 with 4-4 in same rank (S+H or D+C)."""
    if sorted(sh, reverse=True) != [4, 4, 3, 2]:
        return False
    return (
        (shape_len(sh, Suit.SPADES) == 4 and shape_len(sh, Suit.HEARTS) == 4)
        or (shape_len(sh, Suit.DIAMONDS) == 4 and shape_len(sh, Suit.CLUBS) == 4)
    )


def _is_4432_same_shape(sh) -> bool:
    """4432 with 4-4 neither same color nor same rank (S+D or H+C)."""
    if sorted(sh, reverse=True) != [4, 4, 3, 2]:
        return False
    return (
        (shape_len(sh, Suit.SPADES) == 4 and shape_len(sh, Suit.DIAMONDS) == 4)
        or (shape_len(sh, Suit.HEARTS) == 4 and shape_len(sh, Suit.CLUBS) == 4)
    )


def _show_doubleton() -> RelayNode:
    """CRASH exact doubleton step table: 2NT=S, 3C=C, 3D=D, 3H+=H (zooms controls)."""
    return options(
        tell("2 spades", from_pred(lambda sh: shape_len(sh, Suit.SPADES) == 2)),
        tell("2 clubs", from_pred(lambda sh: shape_len(sh, Suit.CLUBS) == 2)),
        tell("2 diamonds", from_pred(lambda sh: shape_len(sh, Suit.DIAMONDS) == 2)),
        tell(
            "2 hearts",
            from_pred(lambda sh: shape_len(sh, Suit.HEARTS) == 2),
            is_zoom_controls=True,
        ),
    )


def _balanced_4333_minor() -> RelayNode:
    return options(
        tell("3334", from_pred(lambda sh: sh == (3, 3, 3, 4))),
        tell("3343", from_pred(lambda sh: sh == (3, 3, 4, 3)), is_zoom_controls=True),
    )


def _balanced_4333_major() -> RelayNode:
    return options(
        tell("3433", from_pred(lambda sh: sh == (3, 4, 3, 3))),
        tell("4333", from_pred(lambda sh: sh == (4, 3, 3, 3)), is_zoom_controls=True),
    )


# ---------------------------------------------------------------------------
# Full positive-response TOSR system (1C - non-1D)
# ---------------------------------------------------------------------------


def build_tosr_system() -> RelayNode:
    """Construct Alan & Michael's homebrew TOSR positive-response tree."""

    # 1H: spades positive (1-suiter S, 2-suiter S+X, 3-suiter both majors)
    spades_branch = then(
        tell(
            "positive with spades",
            from_pred(
                lambda sh: _is_1suited_with(sh, Suit.SPADES)
                or _is_2suited_pair(sh, Suit.SPADES, Suit.HEARTS)
                or _is_2suited_pair(sh, Suit.SPADES, Suit.DIAMONDS)
                or _is_2suited_pair(sh, Suit.SPADES, Suit.CLUBS)
                or _is_both_majors_3suiter(sh)
            ),
            shown=(Suit.SPADES,),
        ),
        zoom_to(
            options(
                # 1NT: also has hearts (S+H 2-suiter or both-majors 3-suiter)
                then(
                    tell(
                        "also hearts",
                        from_pred(
                            lambda sh: _is_2suited_pair(sh, Suit.SPADES, Suit.HEARTS)
                            or _is_both_majors_3suiter(sh)
                        ),
                        shown=(Suit.SPADES, Suit.HEARTS),
                    ),
                    zoom_to(
                        # 2D: 3-suiter with both majors (short minor)
                        then(
                            tell(
                                "3-suiter with both majors",
                                from_pred(_is_both_majors_3suiter),
                                shown=(Suit.SPADES, Suit.HEARTS),
                                add_tags=("3-suiter",),
                            ),
                            _three_suiter_tree(),
                        ),
                        # 2H=rev, 2S=55+, 2NT+=normal S+H
                        _two_suiter_type_tree(Suit.SPADES, Suit.HEARTS),
                    ),
                ),
                # 2C: also diamonds (S+D 2-suiter)
                then(
                    tell(
                        "also diamonds (S+D)",
                        from_pred(lambda sh: _is_2suited_pair(sh, Suit.SPADES, Suit.DIAMONDS)),
                        shown=(Suit.SPADES, Suit.DIAMONDS),
                    ),
                    _two_suiter_type_tree(Suit.SPADES, Suit.DIAMONDS),
                ),
                # 2D: also clubs, NOT reverser (S+C 2-suiter)
                then(
                    tell(
                        "also clubs, not reverser (S+C)",
                        from_pred(
                            lambda sh: _is_2suited_pair(sh, Suit.SPADES, Suit.CLUBS)
                            and not _is_reverser(sh, Suit.SPADES, Suit.CLUBS)
                        ),
                        shown=(Suit.SPADES, Suit.CLUBS),
                    ),
                    _two_suiter_no_reverser_tree(Suit.SPADES, Suit.CLUBS),
                ),
                # 2H: reverser S+C (5+C, 4S)
                then(
                    tell(
                        "reverser (5+♣, 4♠)",
                        from_pred(lambda sh: _is_reverser(sh, Suit.SPADES, Suit.CLUBS)),
                        shown=(Suit.CLUBS, Suit.SPADES),
                        add_tags=("2-suiter", "reverser"),
                    ),
                    _two_suiter_shape_tree(),
                ),
            ),
            # 2S+: 1-suited spades
            then(
                tell(
                    "1-suited spades",
                    from_pred(lambda sh: _is_1suited_with(sh, Suit.SPADES)),
                    shown=(Suit.SPADES,),
                    add_tags=("1-suiter",),
                ),
                _one_suiter_tree(),
                skip_relay=True,
            ),
        ),
    )

    # 1S: balanced (4432/4333) OR both red suits (H+D)
    bal_or_reds_branch = then(
        tell(
            "balanced or both reds",
            from_pred(
                lambda sh: _is_balanced_shape(sh)
                or _is_2suited_pair(sh, Suit.HEARTS, Suit.DIAMONDS)
            ),
        ),
        zoom_to(
            options(
                # 2C: both reds (H+D)
                then(
                    tell(
                        "both reds (♥+♦)",
                        from_pred(lambda sh: _is_2suited_pair(sh, Suit.HEARTS, Suit.DIAMONDS)),
                        shown=(Suit.HEARTS, Suit.DIAMONDS),
                    ),
                    _two_suiter_type_tree(Suit.HEARTS, Suit.DIAMONDS),
                ),
                # 2D: 4432 same color OR 4333 with 4m
                then(
                    tell(
                        "4432 same color or 4333 with 4m",
                        from_pred(
                            lambda sh: _is_4432_same_color(sh)
                            or sh in ((3, 3, 4, 3), (3, 3, 3, 4))
                        ),
                        add_tags=("balanced",),
                    ),
                    zoom_to(
                        then(
                            tell(
                                "4333 with 4m",
                                from_pred(lambda sh: sh in ((3, 3, 4, 3), (3, 3, 3, 4))),
                                add_tags=("balanced", "4333"),
                            ),
                            _balanced_4333_minor(),
                        ),
                        then(
                            tell(
                                "4432 same color",
                                from_pred(_is_4432_same_color),
                                add_tags=("balanced", "4432"),
                            ),
                            _show_doubleton(),
                            skip_relay=True,
                        ),
                    ),
                ),
                # 2H: 4432 same rank
                then(
                    tell(
                        "4432 same rank",
                        from_pred(_is_4432_same_rank),
                        add_tags=("balanced", "4432"),
                    ),
                    _show_doubleton(),
                ),
                # 2S: 4333 with 4M
                then(
                    tell(
                        "4333 with 4M",
                        from_pred(lambda sh: sh in ((4, 3, 3, 3), (3, 4, 3, 3))),
                        add_tags=("balanced", "4333"),
                    ),
                    _balanced_4333_major(),
                ),
            ),
            # 2NT+: 4432 same shape (neither same color nor same rank)
            then(
                tell(
                    "4432 same shape",
                    from_pred(_is_4432_same_shape),
                    add_tags=("balanced", "4432"),
                ),
                _show_doubleton(),
                skip_relay=True,
            ),
        ),
    )

    # 1NT: hearts positive (1-suiter H or H+C 2-suiter)
    hearts_branch = then(
        tell(
            "positive with hearts",
            from_pred(
                lambda sh: _is_1suited_with(sh, Suit.HEARTS)
                or _is_2suited_pair(sh, Suit.HEARTS, Suit.CLUBS)
            ),
            shown=(Suit.HEARTS,),
        ),
        zoom_to(
            options(
                # 2D: H+C, not reverser
                then(
                    tell(
                        "also clubs, not reverser (H+C)",
                        from_pred(
                            lambda sh: _is_2suited_pair(sh, Suit.HEARTS, Suit.CLUBS)
                            and not _is_reverser(sh, Suit.HEARTS, Suit.CLUBS)
                        ),
                        shown=(Suit.HEARTS, Suit.CLUBS),
                    ),
                    _two_suiter_no_reverser_tree(Suit.HEARTS, Suit.CLUBS),
                ),
                # 2H: reverser H+C (5+C, 4H)
                then(
                    tell(
                        "reverser (5+♣, 4♥)",
                        from_pred(lambda sh: _is_reverser(sh, Suit.HEARTS, Suit.CLUBS)),
                        shown=(Suit.CLUBS, Suit.HEARTS),
                        add_tags=("2-suiter", "reverser"),
                    ),
                    _two_suiter_shape_tree(),
                ),
            ),
            # 2S+: 1-suited hearts
            then(
                tell(
                    "1-suited hearts",
                    from_pred(lambda sh: _is_1suited_with(sh, Suit.HEARTS)),
                    shown=(Suit.HEARTS,),
                    add_tags=("1-suiter",),
                ),
                _one_suiter_tree(),
                skip_relay=True,
            ),
        ),
    )

    # 2C: diamonds positive (1-suiter D or 3-suiter both minors)
    diamonds_branch = then(
        tell(
            "positive with diamonds",
            from_pred(
                lambda sh: _is_1suited_with(sh, Suit.DIAMONDS)
                or _is_both_minors_3suiter(sh)
            ),
            shown=(Suit.DIAMONDS,),
        ),
        zoom_to(
            # 2H: 3-suiter with both minors (short major)
            then(
                tell(
                    "3-suiter with both minors",
                    from_pred(_is_both_minors_3suiter),
                    shown=(Suit.DIAMONDS, Suit.CLUBS),
                    add_tags=("3-suiter",),
                ),
                _three_suiter_tree(),
            ),
            # 2S+: 1-suited diamonds
            then(
                tell(
                    "1-suited diamonds",
                    from_pred(lambda sh: _is_1suited_with(sh, Suit.DIAMONDS)),
                    shown=(Suit.DIAMONDS,),
                    add_tags=("1-suiter",),
                ),
                _one_suiter_tree(),
                skip_relay=True,
            ),
        ),
    )

    # 2D: 1-suited clubs
    clubs_branch = then(
        tell(
            "1-suited clubs",
            from_pred(lambda sh: _is_1suited_with(sh, Suit.CLUBS)),
            shown=(Suit.CLUBS,),
            add_tags=("1-suiter",),
        ),
        _one_suiter_tree(),
    )

    # 2H+: both minors (zoomed directly over 1C!)
    both_minors_branch = _two_suiter_type_tree(Suit.DIAMONDS, Suit.CLUBS)

    return zoom_to(
        options(
            spades_branch,
            bal_or_reds_branch,
            hearts_branch,
            diamonds_branch,
            clubs_branch,
        ),
        both_minors_branch,
    )


TOSR_SYSTEM: RelayNode = build_tosr_system()
