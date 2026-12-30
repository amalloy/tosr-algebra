# Algebra-Driven Design Notes for `tosr-algebra`

## Why `algebra.txt` Felt Overwhelming

In `algebra.txt`, you were trying to solve **two hard problems at once** without first fixing a concrete *denotational model* (in Sandy Maguire's *Algebra-Driven Design* sense):

1. **Symbolic `Knowledge` simplification** (`has (atLeast 4) Hearts`, `tighten`, `shortage High`, `pattern 5 4 3 1`)
2. **Relay tree composition** (`options`, `then`, `zoomTo`, `learn`)

Once you notice that there are only **560 exact bridge hand shapes** (`C(13 + 3, 3) = 560`), the entire symbolic simplification problem disappears!

## The Three Insights That Unlock Everything

### 1. Ground `Knowledge` in a Finite Exact Set
```haskell
type Shape     = (Int, Int, Int, Int)  -- (S, H, D, C), summing to 13
type Knowledge = Set Shape             -- subset of the 560-shape universe
```
Every law you wrote in `algebra.txt` holds **by construction**:
- `clueless` = `allShapes` (560 shapes)
- `impossible` = `Set.empty`
- `combine` = `Set.intersection` (commutative, associative, idempotent)
- `or` = `Set.union`
- `deny` = `Set.difference allShapes` (the missing combinator needed for zooming!)

### 2. Separate `Context` from `Knowledge`
What makes Symmetric Relay *symmetric* is that a sub-tree like `_two_suiter_shape_tree` or `_one_suiter_tree` does not name specific suits — it talks about:
- `shown :: [Suit]` in **semantic role order** (for a reverser `1H-1S-2C-2D-2H`, `shown = [Diamonds, Spades]`, so `primary = D`, `secondary = S`)
- `unshown :: [Suit]` derived automatically as the remaining suits ordered **high-to-low**

So a shape predicate is simply `Context -> Knowledge`. The exact same sub-tree works unchanged for all 4 single-suiters, all 6 two-suited pairs (normal *and* reverser *and* `5+/5+`), and both 3-suiter families.

### 3. `zoomTo` Is Step-Indexed Choice Without an Intermediate Relay
```python
zoom_to(head, fallback)
```
- Assigns `head`'s explicit branches to `bid + 0, bid + 1, ...` (each followed by opener's next relay via `next_relay`, which skips `3NT` → `4C` and `6NT` → `7C`).
- Assigns `fallback` starting immediately at `bid + len(head.branches)` with **no** intermediate relay.
- Crucially, `head`'s predicate only applies to `head`'s own explicit branches — it never leaks into `fallback`.

## Real Discrepancies Found by Exhaustive 560-Shape Testing

Checking all 560 exact shapes against `michael-tosr-writerup.pdf` immediately caught:

1. **Zero overlapping shapes** — every representable shape has a unique systemic auction.
2. **12 ambiguous outcomes** — exactly the 12 `7(32)1` one-suiter nodes (4 suits × 3 shortage positions), matching Michael's note that 3-2 residues aren't distinguished.
3. **`7600` (8 shapes)** — double-void 7-6 hands are not in the `5+/5+` table (which ends at `7510` / `5710`), alongside the explicitly excluded `7411` (24 shapes) and `8+` card suits.
4. **Minor email typo on page 8** — Michael wrote `1C-1H-1S-1NT-3D == 5431`, omitting opener's `-2C-` relay between `1NT` and `3D`. The generated auction is `1C-1H-1S-1NT-2C-3D`.

## Porting Back to Haskell

If you ever want to write the `.hs` files, the translation from `tosr/algebra.py` is 1-to-1:
- `Knowledge` → `newtype Knowledge = Knowledge (Set Shape)` (or `IntSet` over `0..559`!)
- `Context` → `data Context = Context { ctxKnowledge :: Knowledge, ctxShown :: [Suit], ctxTags :: Set Text }`
- `RelayNode` → `data RelaySystem` with constructors `Tell`, `Then`, `Options`, `ZoomTo`
- `expand_system` → `expand :: RelaySystem -> [AuctionOutcome]`
- `tests/test_tosr.py` → QuickCheck properties + exhaustive `allShapes` coverage check.
