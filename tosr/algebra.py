"""Core algebra for describing bridge relay systems.

This follows the Algebra-Driven Design approach sketched in `algebra.txt`,
grounding the semantics in a finite, exact model:

    Knowledge  = frozenset[Shape]          (where sum(Shape) == 13, 560 shapes total)

Because the universe of exact bridge shapes is finite and tiny (560 shapes),
all `Knowledge` laws hold by construction:

    combine  = intersection   (commutative, associative, idempotent)
    or_      = union          (commutative, associative, idempotent, distributive)
    deny     = complement     (makes `options` / `zoom_to` exact!)
    clueless = all 560 shapes (identity for combine)
    impossible = empty set    (absorbing element for combine)

Context-dependent predicates (`shortage High`, `pattern 5 4 3 1`, `has_suit`)
are modeled as `Predicate = Callable[[Context], Knowledge]`, where `Context`
tracks which suits have already been assigned roles (e.g. primary/secondary
suit in a 2-suiter, or the unshown suits in descending rank order).
"""

from __future__ import annotations

from dataclasses import dataclass, field
from enum import IntEnum
from typing import Callable, Iterable, Sequence

# ---------------------------------------------------------------------------
# Fundamental bridge types
# ---------------------------------------------------------------------------


class Suit(IntEnum):
    """Bridge suits ordered from lowest (Clubs) to highest (Spades)."""

    CLUBS = 0
    DIAMONDS = 1
    HEARTS = 2
    SPADES = 3

    def __str__(self) -> str:
        return SUIT_SYMBOLS[self]

    @property
    def letter(self) -> str:
        return SUIT_LETTERS[self]


SUIT_SYMBOLS: dict[Suit, str] = {
    Suit.CLUBS: "♣",
    Suit.DIAMONDS: "♦",
    Suit.HEARTS: "♥",
    Suit.SPADES: "♠",
}

SUIT_LETTERS: dict[Suit, str] = {
    Suit.CLUBS: "C",
    Suit.DIAMONDS: "D",
    Suit.HEARTS: "H",
    Suit.SPADES: "S",
}

SUIT_NAMES: dict[Suit, str] = {
    Suit.CLUBS: "clubs",
    Suit.DIAMONDS: "diamonds",
    Suit.HEARTS: "hearts",
    Suit.SPADES: "spades",
}

# Standard high-to-low display order: S, H, D, C
SUITS_HIGH_TO_LOW: tuple[Suit, ...] = (
    Suit.SPADES,
    Suit.HEARTS,
    Suit.DIAMONDS,
    Suit.CLUBS,
)

# Exact shape stored as (spades, hearts, diamonds, clubs), summing to 13.
Shape = tuple[int, int, int, int]


def shape_len(shape: Shape, suit: Suit) -> int:
    """Return the length of `suit` in `shape`."""
    # shape is (S, H, D, C)
    return shape[3 - int(suit)]


def format_shape(shape: Shape) -> str:
    """Format a shape as e.g. '5=2=3=3'."""
    return "=".join(str(x) for x in shape)


def all_shapes() -> frozenset[Shape]:
    """Generate all 560 exact bridge shapes (s + h + d + c = 13)."""
    shapes: list[Shape] = []
    for s in range(14):
        for h in range(14 - s):
            for d in range(14 - s - h):
                c = 13 - s - h - d
                shapes.append((s, h, d, c))
    return frozenset(shapes)


UNIVERSE: frozenset[Shape] = all_shapes()


# ---------------------------------------------------------------------------
# Bids and step arithmetic
# ---------------------------------------------------------------------------


@dataclass(frozen=True, order=True)
class Bid:
    """A bridge call in an uncontested auction (1C through 7NT)."""

    level: int
    strain: int  # 0=C, 1=D, 2=H, 3=S, 4=NT

    def __post_init__(self) -> None:
        if not (1 <= self.level <= 7):
            raise ValueError(f"Invalid level: {self.level}")
        if not (0 <= self.strain <= 4):
            raise ValueError(f"Invalid strain: {self.strain}")

    @property
    def index(self) -> int:
        """0-based index: 1C=0, 1D=1, ..., 7NT=34."""
        return (self.level - 1) * 5 + self.strain

    @staticmethod
    def from_index(idx: int) -> Bid:
        if not (0 <= idx <= 34):
            raise ValueError(f"Bid index out of range: {idx}")
        return Bid(idx // 5 + 1, idx % 5)

    def step(self, n: int = 1) -> Bid:
        """Return the bid `n` steps above this bid."""
        return Bid.from_index(self.index + n)

    def __str__(self) -> str:
        strains = ("♣", "♦", "♥", "♠", "NT")
        return f"{self.level}{strains[self.strain]}"

    def ascii(self) -> str:
        strains = ("C", "D", "H", "S", "NT")
        return f"{self.level}{strains[self.strain]}"


STRAIN_MAP = {
    "C": 0, "♣": 0,
    "D": 1, "♦": 1,
    "H": 2, "♥": 2,
    "S": 3, "♠": 3,
    "NT": 4, "N": 4,
}


def parse_bid(text: str) -> Bid:
    """Parse a bid string like '1H', '2NT', '3♣', '1n'."""
    t = text.strip().upper().replace(" ", "")
    if len(t) < 2 or not t[0].isdigit():
        raise ValueError(f"Cannot parse bid: {text!r}")
    level = int(t[0])
    strain_str = t[1:]
    if strain_str not in STRAIN_MAP:
        raise ValueError(f"Cannot parse bid strain: {text!r}")
    return Bid(level, STRAIN_MAP[strain_str])


def next_relay(bid: Bid, skip_3nt: bool = True, skip_6nt: bool = True) -> Bid:
    """Compute opener's default next relay bid after responder's `bid`.

    Per Meta rule 1 in Michael's writeup:
    3NT and 6NT are never a relay; when the cheapest bid would be 3NT or 6NT,
    opener bids 4C or 7C instead.
    """
    cand = bid.step(1)
    if skip_3nt and cand.level == 3 and cand.strain == 4:
        return Bid(4, 0)
    if skip_6nt and cand.level == 6 and cand.strain == 4:
        return Bid(7, 0)
    return cand


# ---------------------------------------------------------------------------
# Knowledge algebra (exact finite-set semantics)
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class Knowledge:
    """A set of possible exact shapes, with an optional human-readable label."""

    shapes: frozenset[Shape]
    notes: tuple[str, ...] = ()

    def __and__(self, other: Knowledge) -> Knowledge:
        return combine(self, other)

    def __or__(self, other: Knowledge) -> Knowledge:
        return either(self, other)

    def __invert__(self) -> Knowledge:
        return deny(self)

    def is_impossible(self) -> bool:
        return len(self.shapes) == 0

    def is_exact(self) -> bool:
        return len(self.shapes) == 1

    def __len__(self) -> int:
        return len(self.shapes)


CLUELESS = Knowledge(UNIVERSE, ())
IMPOSSIBLE = Knowledge(frozenset(), ())


def clueless() -> Knowledge:
    return CLUELESS


def impossible() -> Knowledge:
    return IMPOSSIBLE


def combine(a: Knowledge, b: Knowledge) -> Knowledge:
    """Conjunction / intersection of knowledge."""
    shapes = a.shapes & b.shapes
    if not shapes:
        return IMPOSSIBLE
    if a is CLUELESS:
        return b
    if b is CLUELESS:
        return a
    notes = tuple(dict.fromkeys(a.notes + b.notes))
    return Knowledge(shapes, notes)


def either(a: Knowledge, b: Knowledge) -> Knowledge:
    """Disjunction / union of knowledge."""
    shapes = a.shapes | b.shapes
    notes = tuple(dict.fromkeys(a.notes + b.notes))
    return Knowledge(shapes, notes)


def deny(a: Knowledge) -> Knowledge:
    """Negation / complement within the 560-shape universe."""
    return Knowledge(UNIVERSE - a.shapes, ())


def with_note(k: Knowledge, note: str) -> Knowledge:
    """Attach a human-readable description to a piece of knowledge."""
    return Knowledge(k.shapes, (note,) if note else ())


def from_pred(pred: Callable[[Shape], bool], note: str = "") -> Knowledge:
    """Build Knowledge from a predicate over exact shapes."""
    return Knowledge(frozenset(sh for sh in UNIVERSE if pred(sh)), (note,) if note else ())


# ---------------------------------------------------------------------------
# Range algebra (from algebra.txt)
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class Range:
    """Constraint on the length of a single suit (0..13)."""

    lo: int
    hi: int

    def __post_init__(self) -> None:
        if self.lo > self.hi:
            object.__setattr__(self, "lo", 14)
            object.__setattr__(self, "hi", -1)

    @property
    def is_invalid(self) -> bool:
        return self.lo > self.hi

    @property
    def is_unlimited(self) -> bool:
        return self.lo <= 0 and self.hi >= 13

    def matches(self, length: int) -> bool:
        return self.lo <= length <= self.hi


UNLIMITED = Range(0, 13)
INVALID_RANGE = Range(14, -1)


def exactly(n: int) -> Range:
    return Range(n, n)


def at_least(n: int) -> Range:
    return Range(n, 13)


def at_most(n: int) -> Range:
    return Range(0, n)


def tighten(r1: Range, r2: Range) -> Range:
    """Intersect two length ranges (commutative, associative, idempotent)."""
    if r1.is_invalid or r2.is_invalid:
        return INVALID_RANGE
    lo = max(r1.lo, r2.lo)
    hi = min(r1.hi, r2.hi)
    if lo > hi:
        return INVALID_RANGE
    return Range(lo, hi)


def has_range(r: Range, suit: Suit) -> Knowledge:
    """Knowledge that `suit` has length within `r`."""
    if r.is_invalid:
        return IMPOSSIBLE
    if r.is_unlimited:
        return CLUELESS
    return from_pred(lambda sh: r.matches(shape_len(sh, suit)), f"{suit} {r.lo}-{r.hi}")


# ---------------------------------------------------------------------------
# Context: what suits have been shown so far (the key to symmetry!)
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class Context:
    """Tracks contextual knowledge carried down a relay branch.

    Attributes:
        knowledge: All exact shapes still consistent with the auction so far.
        shown:     Suits already identified, in semantic role order (e.g.
                   primary suit first, secondary suit second — NOT necessarily
                   descending rank!). For a reverser 1H..2C..2H, primary is D
                   and secondary is S, so shown = (DIAMONDS, SPADES).
        short_suit: For 2-suited/3-suited/1-suited relays once shortage has
                   been narrowed to a specific unshown suit (or None).
        tags:      Arbitrary immutable flags (e.g. 'balanced', 'reverser',
                   'normal', 'long_legged', 'even', 'high_short', 'low_short',
                   'zoom_controls').
    """

    knowledge: Knowledge = CLUELESS
    shown: tuple[Suit, ...] = ()
    short_suit: Suit | None = None
    tags: frozenset[str] = field(default_factory=frozenset)

    @property
    def unshown(self) -> tuple[Suit, ...]:
        """Unshown suits ordered HIGH to LOW (S, H, D, C)."""
        return tuple(s for s in SUITS_HIGH_TO_LOW if s not in self.shown)

    def refine(
        self,
        k: Knowledge,
        *,
        shown: tuple[Suit, ...] | None = None,
        short_suit: Suit | None = None,
        add_tags: Iterable[str] = (),
    ) -> Context:
        return Context(
            knowledge=combine(self.knowledge, k),
            shown=self.shown if shown is None else shown,
            short_suit=self.short_suit if short_suit is None else short_suit,
            tags=self.tags | frozenset(add_tags),
        )


# ---------------------------------------------------------------------------
# Relay System AST / Combinators
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class RelayNode:
    """A node in a relay decision tree.

    This is the concrete realization of `algebra.txt`'s `RelaySystem`:
    - A leaf node (`branches` empty) represents a terminal shape state where
      controls / DCB / keycard can begin.
    - An internal node represents a question answered by responder's steps:
        - `options`: explicit step choices `branches[0], branches[1], ...`
        - `zoom`: optional final choice that implicitly denies all earlier
          options and immediately continues with the zoomed sub-tree at the
          next step index (the exact `zoomTo` combinator from `algebra.txt`!).
    """

    label: str
    eval_ctx: Callable[[Context], Context]
    branches: tuple[RelayNode, ...] = ()
    zoom: RelayNode | None = None
    is_zoom_controls: bool = False  # True when final step also zooms into controls (2, 3, 4, ...)
    skip_relay: bool = False        # True when opener does NOT relay between parent and child
    note: str = ""                  # Extra system note (e.g. "7321 or 7231; 3-2 unresolved")
    representable: bool = True      # False for explicitly excluded hands (e.g. 7411, 8+)


def tell(
    label: str,
    pred: Knowledge | Callable[[Context], Knowledge],
    *,
    shown: Callable[[Context], tuple[Suit, ...]] | tuple[Suit, ...] | None = None,
    short_suit: Callable[[Context], Suit | None] | Suit | None = None,
    add_tags: Iterable[str] = (),
    note: str = "",
    is_zoom_controls: bool = False,
) -> RelayNode:
    """Create a leaf `RelayNode` that records knowledge and optional context updates."""

    def _apply(ctx: Context) -> Context:
        k = pred(ctx) if callable(pred) else pred
        if label:
            k = Knowledge(k.shapes, k.notes + (label,) if label not in k.notes else k.notes)
        sh = shown(ctx) if callable(shown) else shown
        ss = short_suit(ctx) if callable(short_suit) else short_suit
        return ctx.refine(k, shown=sh, short_suit=ss, add_tags=add_tags)

    return RelayNode(
        label=label,
        eval_ctx=_apply,
        note=note,
        is_zoom_controls=is_zoom_controls,
    )


def then(head: RelayNode, body: RelayNode, *, skip_relay: bool = False) -> RelayNode:
    """Sequence a step's knowledge with the follow-up relay sub-tree."""

    def _apply(ctx: Context) -> Context:
        return head.eval_ctx(ctx)

    return RelayNode(
        label=head.label,
        eval_ctx=_apply,
        branches=body.branches,
        zoom=body.zoom,
        is_zoom_controls=body.is_zoom_controls or head.is_zoom_controls,
        skip_relay=skip_relay or body.skip_relay,
        note=head.note or body.note,
    )


def options(
    *choices: RelayNode,
    label: str = "",
    skip_relay: bool = False,
) -> RelayNode:
    """Responder chooses among explicit steps `choices[0], choices[1], ...`."""
    return RelayNode(
        label=label,
        eval_ctx=lambda ctx: ctx,
        branches=tuple(choices),
        skip_relay=skip_relay,
    )


def zoom_to(
    head: RelayNode,
    fallback: RelayNode,
    *,
    skip_relay: bool = False,
) -> RelayNode:
    """The signature combinator of symmetric relay (`zoomTo` from `algebra.txt`).

    `head` supplies explicit step(s) (either a single `RelayNode` or an
    `options(...)` container). If responder bypasses all explicit steps of
    `head`, they implicitly commit to the *negation* of those steps and
    immediately zoom into `fallback` starting at the very next step index!
    """
    is_options_container = bool(head.branches) and not head.label
    if is_options_container:
        explicit = head.branches
        label = head.label
        eval_ctx = head.eval_ctx
    else:
        explicit = (head,)
        label = ""
        eval_ctx = lambda ctx: ctx
    return RelayNode(
        label=label,
        eval_ctx=eval_ctx,
        branches=explicit,
        zoom=fallback,
        skip_relay=skip_relay,
    )


# ---------------------------------------------------------------------------
# Concrete semantics: expanding a RelayNode into concrete (bid_seq, Context)
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class AuctionOutcome:
    """One concrete terminal (or intermediate) auction line in a relay system."""

    bids: tuple[Bid, ...]       # Responder's bids only? No: FULL auction after 1C!
    context: Context
    labels: tuple[str, ...]
    note: str = ""
    is_zoom_controls: bool = False

    @property
    def shapes(self) -> frozenset[Shape]:
        return self.context.knowledge.shapes

    def format_auction(self) -> str:
        return " - ".join(str(b) for b in self.bids)


def _expand(
    node: RelayNode,
    ctx: Context,
    prefix_bids: tuple[Bid, ...],
    start_bid: Bid,
    labels: tuple[str, ...],
    *,
    include_relay: bool,
    out: list[AuctionOutcome],
) -> None:
    """Recursively expand `node` starting responder's step options at `start_bid`."""
    cur_ctx = node.eval_ctx(ctx)
    cur_labels = labels + ((node.label,) if node.label else ())

    # Leaf node: emit an outcome.
    if not node.branches and node.zoom is None:
        if not cur_ctx.knowledge.is_impossible():
            out.append(
                AuctionOutcome(
                    bids=prefix_bids,
                    context=cur_ctx,
                    labels=cur_labels,
                    note=node.note,
                    is_zoom_controls=node.is_zoom_controls,
                )
            )
        return

    # If this node is reached from a parent `then`, opener may relay before responder bids.
    cur_bid = start_bid
    cur_prefix = prefix_bids
    if include_relay and not node.skip_relay:
        relay_bid = next_relay(cur_prefix[-1])
        cur_prefix = cur_prefix + (relay_bid,)
        cur_bid = relay_bid.step(1)

    # Expand explicit step branches at cur_bid, cur_bid+1, ...
    step_idx = 0
    for branch in node.branches:
        resp_bid = cur_bid.step(step_idx)
        _expand(
            branch,
            cur_ctx,
            cur_prefix + (resp_bid,),
            resp_bid.step(1),
            cur_labels,
            include_relay=True,
            out=out,
        )
        step_idx += 1

    # Expand zoomed fallback starting right at cur_bid + len(branches) (NO relay!)
    if node.zoom is not None:
        zoom_start = cur_bid.step(step_idx)
        _expand(
            node.zoom,
            cur_ctx,
            cur_prefix,
            zoom_start,
            cur_labels,
            include_relay=False,
            out=out,
        )


def expand_system(
    root: RelayNode,
    opening: Bid = Bid(1, 0),  # 1C
    start_bid: Bid = Bid(1, 2),  # 1H (after 1C, skipping 1D negative)
) -> list[AuctionOutcome]:
    """Expand a relay system into all reachable terminal auction lines."""
    outcomes: list[AuctionOutcome] = []
    _expand(
        root,
        Context(),
        (opening,),
        start_bid,
        (),
        include_relay=False,
        out=outcomes,
    )
    return outcomes


def _step_desc(node: RelayNode, ctx: Context, start_bid: Bid) -> list[tuple[Bid, RelayNode, Context]]:
    """Expand one level of choices for display/documentation."""
    rows: list[tuple[Bid, RelayNode, Context]] = []
    step_idx = 0
    for branch in node.branches:
        bid = start_bid.step(step_idx)
        rows.append((bid, branch, branch.eval_ctx(ctx)))
        step_idx += 1
    if node.zoom is not None:
        rows.extend(_step_desc(node.zoom, ctx, start_bid.step(step_idx)))
    return rows


# ---------------------------------------------------------------------------
# High-level indexing: encoder (Shape -> Auction) and decoder (Auction -> Knowledge)
# ---------------------------------------------------------------------------


@dataclass
class RelayIndex:
    """Fast lookup tables derived from expanding a `RelayNode`."""

    outcomes: list[AuctionOutcome]
    by_shape: dict[Shape, list[AuctionOutcome]]
    by_auction: dict[tuple[Bid, ...], AuctionOutcome]

    @staticmethod
    def build(root: RelayNode) -> RelayIndex:
        outcomes = expand_system(root)
        by_shape: dict[Shape, list[AuctionOutcome]] = {}
        by_auction: dict[tuple[Bid, ...], AuctionOutcome] = {}
        for o in outcomes:
            # Key by full auction tuple
            by_auction[o.bids] = o
            for sh in o.shapes:
                by_shape.setdefault(sh, []).append(o)
        return RelayIndex(outcomes=outcomes, by_shape=by_shape, by_auction=by_auction)

    def encode(self, shape: Shape) -> list[AuctionOutcome]:
        """Return all systemic auctions for `shape` (empty if unrepresentable)."""
        return self.by_shape.get(shape, [])

    def decode(self, bids: Sequence[Bid]) -> AuctionOutcome | None:
        """Return the exact outcome for a full auction sequence (starting with 1C)."""
        return self.by_auction.get(tuple(bids))

    def decode_prefix(self, bids: Sequence[Bid]) -> frozenset[Shape]:
        """Return all shapes consistent with an auction prefix."""
        prefix = tuple(bids)
        shapes: set[Shape] = set()
        for o in self.outcomes:
            if len(o.bids) >= len(prefix) and o.bids[: len(prefix)] == prefix:
                shapes.update(o.shapes)
        return frozenset(shapes)

    def unrepresentable_shapes(self) -> frozenset[Shape]:
        """Shapes in the 560-shape universe not covered by any auction."""
        covered = set(self.by_shape.keys())
        return UNIVERSE - covered

    def overlapping_shapes(self) -> dict[Shape, list[AuctionOutcome]]:
        """Shapes assigned to more than one auction (should be empty!)."""
        return {sh: lst for sh, lst in self.by_shape.items() if len(lst) > 1}

    def ambiguous_outcomes(self) -> list[AuctionOutcome]:
        """Outcomes that represent 2+ exact shapes (e.g. 7321/7231)."""
        return [o for o in self.outcomes if len(o.shapes) > 1]
