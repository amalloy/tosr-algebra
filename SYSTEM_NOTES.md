# Homebrew TOSR Strong 1♣ Positive Responses

*Automatically generated from the single-source-of-truth relay algebra in* [`tosr/system.py`](tosr/system.py) *(derived from `michael-tosr-writerup.pdf`).*

## Scope & Meta Rules

- **Scope**: Uncontested positive responses (non-`1♦`) to a strong `1♣` opening (8+ HCP and 2+ AK controls, where A=2, K=1).
- **Meta Rule 1 (3NT / 6NT)**: `3NT` and `6NT` by the `1♣` opener are never a relay; they are to play. When the cheapest relay would be `3NT` or `6NT`, opener relays with `4♣` or `7♣` instead.
- **Meta Rule 2 (4♦ Flag)**: A skip to `4♦` by opener is usually the transfer signoff flag (responder bids `4♥` for pass/correct), except when `4♦` is the cheapest relay or the 4th keycard ask.
- **Zooming**: When a question has a fixed number of answers, the final answer is implicit and immediately zooms into the next question at the next step.
- **After Exact Shape**: At or below `3♠`, the cheapest step asks for controls (starting at 2). Skipping controls breaks to keycard in suit length order (ties broken high-to-low). Over a control response at `3NT` or below, the cheapest step begins normal Denial Cue Bidding (DCB).

## Coverage Audit (All 560 Exact Bridge Shapes)

| Metric | Value |
| :--- | ---: |
| Total exact shapes (`s+h+d+c = 13`) | 560 |
| Covered shapes | 312 |
| Unrepresentable shapes | 248 |
| Terminal shape-showing auctions | 300 |
| Overlapping shapes (bugs) | 0 |
| Ambiguous outcomes (`7(32)1`) | 12 (24 shapes) |

### Auctions by Hand Category

| Category | Terminal Auctions |
| :--- | ---: |
| 1-Suiter | 64 |
| 2-Suiter (5-5+) | 96 |
| 2-Suiter (Normal) | 54 |
| 2-Suiter (Reverser) | 54 |
| 3-Suiter | 16 |
| Balanced | 16 |

### Unrepresentable Patterns

Every shape below is intentionally excluded from the structure (bid as a nearby pattern such as `7321` or `6421` per the writeup):

- **8+ card suits**: cannot be shown in the 1-/2-suiter tables.
- **`7411`** (4 suits × 6 arrangements = 24 shapes): excluded to save space on `5422`.
- **`7600`** (8 shapes): the `5+/5+` table stops at `7510` / `5710`.

### Ambiguous Outcomes (`7321` / `7231`)

In the 1-suiter table, `3♠` shows `7(32)1` without resolving which side suit is the 3-card suit and which is the 2-card suit:

| Auction | Possible Shapes |
| :--- | :--- |
| `1♣ - 1♥ - 1♠ - 2♠ - 2NT - 3♠` | `7=1=2=3`, `7=1=3=2` |
| `1♣ - 1♥ - 1♠ - 2NT - 3♣ - 3♠` | `7=2=1=3`, `7=3=1=2` |
| `1♣ - 1♥ - 1♠ - 3♠` | `7=2=3=1`, `7=3=2=1` |
| `1♣ - 1NT - 2♣ - 2♠ - 2NT - 3♠` | `1=7=2=3`, `1=7=3=2` |
| `1♣ - 1NT - 2♣ - 2NT - 3♣ - 3♠` | `2=7=1=3`, `3=7=1=2` |
| `1♣ - 1NT - 2♣ - 3♠` | `2=7=3=1`, `3=7=2=1` |
| `1♣ - 2♣ - 2♦ - 2♠ - 2NT - 3♠` | `1=2=7=3`, `1=3=7=2` |
| `1♣ - 2♣ - 2♦ - 2NT - 3♣ - 3♠` | `2=1=7=3`, `3=1=7=2` |
| `1♣ - 2♣ - 2♦ - 3♠` | `2=3=7=1`, `3=2=7=1` |
| `1♣ - 2♦ - 2♥ - 2♠ - 2NT - 3♠` | `1=2=3=7`, `1=3=2=7` |
| `1♣ - 2♦ - 2♥ - 2NT - 3♣ - 3♠` | `2=1=3=7`, `3=1=2=7` |
| `1♣ - 2♦ - 2♥ - 3♠` | `2=3=1=7`, `3=2=1=7` |

## First-Round Positive Summary

| Response | Meaning |
| :--- | :--- |
| `1♥` | Spades positive (1-suiter ♠, 2-suiter ♠+X, or 3-suiter both majors) |
| `1♠` | Balanced (`4432` or `4333`) or both red suits (`♥+♦`) |
| `1NT` | Hearts positive (1-suiter ♥ or 2-suiter ♥+♣) |
| `2♣` | Diamonds positive (1-suiter ♦ or 3-suiter both minors) |
| `2♦` | Clubs 1-suiter |
| `2♥` | Both minors reverser (`5+♣, 4♦`) |
| `2♠` | Both minors long-legged (`5+♣, 5+♦`) |
| `2NT+` | Both minors normal (`5+♦, 4♣`), zoomed to shortage/shape |

## Complete Generated Relay Tree

> Every line below is expanded directly from `TOSR_SYSTEM` by running `zoom_to` and `next_relay` step arithmetic.

- **1♥**: positive with spades (135 shapes) *(relay 1♠)*
  - **1NT**: also hearts (44 shapes) *(relay 2♣)*
    - **2♦**: 3-suiter with both majors (8 shapes) *(relay 2♥)*
      - **2♠**: high shortage (0-1) (4 shapes) *(relay 2NT)*
        - **3♣**: 4441 → `4=4=1=4`
        - **3♦**: 5440 (higher shown suit 5) → `5=4=0=4`
        - **3♥**: 5440 (lower shown suit 5) → `4=5=0=4`
        - **3♠**: 5440 (other unshown suit 5) → `4=4=0=5` *(zooms controls)*
      - **2NT**: 4441 → `4=4=4=1`
      - **3♣**: 5440 (higher shown suit 5) → `5=4=4=0`
      - **3♦**: 5440 (lower shown suit 5) → `4=5=4=0`
      - **3♥**: 5440 (other unshown suit 5) → `4=4=5=0` *(zooms controls)*
    - **2♥**: reverser (5+♥, 4♠) (9 shapes) *(relay 2♠)*
      - **2NT**: high shortage (4 shapes) *(relay 3♣)*
        - **3♦**: 5431 → `4=5=1=3`
        - **3♥**: 6421 → `4=6=1=2`
        - **3♠**: 6430 → `4=6=0=3`
        - **3NT**: 7420 → `4=7=0=2` *(zooms controls)*
      - **3♣**: even shortage (5422) → `4=5=2=2`
      - **3♦**: 5431 → `4=5=3=1`
      - **3♥**: 6421 → `4=6=2=1`
      - **3♠**: 6430 → `4=6=3=0`
      - **3NT**: 7420 → `4=7=2=0` *(zooms controls)*
    - **2♠**: long-legged (5+♠, 5+♥) (18 shapes) *(relay 2NT)*
      - **3♣**: high shortage (0-1) (12 shapes) *(relay 3♦)*
        - **3♥**: 5521 → `5=5=1=2`
        - **3♠**: 5530 → `5=5=0=3`
        - **3NT**: 6520 (higher suit 6) → `6=5=0=2`
        - **4♣**: 5620 (lower suit 6) → `5=6=0=2`
        - **4♦**: 6610 → `6=6=0=1`
        - **4♥**: 7510 (higher suit 7) → `7=5=0=1`
        - **4♠**: 5710 (lower suit 7) → `5=7=0=1` *(zooms controls)*
      - **3♦**: 1-1 in unshown suits (2 shapes) *(relay 3♥)*
        - **3♠**: 6511 (higher suit 6) → `6=5=1=1`
        - **3NT**: 5611 (lower suit 6) → `5=6=1=1` *(zooms controls)*
      - **3♥**: 5521 → `5=5=2=1`
      - **3♠**: 5530 → `5=5=3=0`
      - **3NT**: 6520 (higher suit 6) → `6=5=2=0`
      - **4♣**: 5620 (lower suit 6) → `5=6=2=0`
      - **4♦**: 6610 → `6=6=1=0`
      - **4♥**: 7510 (higher suit 7) → `7=5=1=0`
      - **4♠**: 5710 (lower suit 7) → `5=7=1=0` *(zooms controls)*
    - **2NT**: high shortage (4 shapes) *(relay 3♣)*
      - **3♦**: 5431 → `5=4=1=3`
      - **3♥**: 6421 → `6=4=1=2`
      - **3♠**: 6430 → `6=4=0=3`
      - **3NT**: 7420 → `7=4=0=2` *(zooms controls)*
    - **3♣**: even shortage (5422) → `5=4=2=2`
    - **3♦**: 5431 → `5=4=3=1`
    - **3♥**: 6421 → `6=4=2=1`
    - **3♠**: 6430 → `6=4=3=0`
    - **3NT**: 7420 → `7=4=2=0` *(zooms controls)*
  - **2♣**: also diamonds (S+D) (36 shapes) *(relay 2♦)*
    - **2♥**: reverser (5+♦, 4♠) (9 shapes) *(relay 2♠)*
      - **2NT**: high shortage (4 shapes) *(relay 3♣)*
        - **3♦**: 5431 → `4=1=5=3`
        - **3♥**: 6421 → `4=1=6=2`
        - **3♠**: 6430 → `4=0=6=3`
        - **3NT**: 7420 → `4=0=7=2` *(zooms controls)*
      - **3♣**: even shortage (5422) → `4=2=5=2`
      - **3♦**: 5431 → `4=3=5=1`
      - **3♥**: 6421 → `4=2=6=1`
      - **3♠**: 6430 → `4=3=6=0`
      - **3NT**: 7420 → `4=2=7=0` *(zooms controls)*
    - **2♠**: long-legged (5+♠, 5+♦) (18 shapes) *(relay 2NT)*
      - **3♣**: high shortage (0-1) (12 shapes) *(relay 3♦)*
        - **3♥**: 5521 → `5=1=5=2`
        - **3♠**: 5530 → `5=0=5=3`
        - **3NT**: 6520 (higher suit 6) → `6=0=5=2`
        - **4♣**: 5620 (lower suit 6) → `5=0=6=2`
        - **4♦**: 6610 → `6=0=6=1`
        - **4♥**: 7510 (higher suit 7) → `7=0=5=1`
        - **4♠**: 5710 (lower suit 7) → `5=0=7=1` *(zooms controls)*
      - **3♦**: 1-1 in unshown suits (2 shapes) *(relay 3♥)*
        - **3♠**: 6511 (higher suit 6) → `6=1=5=1`
        - **3NT**: 5611 (lower suit 6) → `5=1=6=1` *(zooms controls)*
      - **3♥**: 5521 → `5=2=5=1`
      - **3♠**: 5530 → `5=3=5=0`
      - **3NT**: 6520 (higher suit 6) → `6=2=5=0`
      - **4♣**: 5620 (lower suit 6) → `5=2=6=0`
      - **4♦**: 6610 → `6=1=6=0`
      - **4♥**: 7510 (higher suit 7) → `7=1=5=0`
      - **4♠**: 5710 (lower suit 7) → `5=1=7=0` *(zooms controls)*
    - **2NT**: high shortage (4 shapes) *(relay 3♣)*
      - **3♦**: 5431 → `5=1=4=3`
      - **3♥**: 6421 → `6=1=4=2`
      - **3♠**: 6430 → `6=0=4=3`
      - **3NT**: 7420 → `7=0=4=2` *(zooms controls)*
    - **3♣**: even shortage (5422) → `5=2=4=2`
    - **3♦**: 5431 → `5=3=4=1`
    - **3♥**: 6421 → `6=2=4=1`
    - **3♠**: 6430 → `6=3=4=0`
    - **3NT**: 7420 → `7=2=4=0` *(zooms controls)*
  - **2♦**: also clubs, not reverser (S+C) (27 shapes) *(relay 2♥)*
    - **2♠**: long-legged (5+♠, 5+♣) (18 shapes) *(relay 2NT)*
      - **3♣**: high shortage (0-1) (12 shapes) *(relay 3♦)*
        - **3♥**: 5521 → `5=1=2=5`
        - **3♠**: 5530 → `5=0=3=5`
        - **3NT**: 6520 (higher suit 6) → `6=0=2=5`
        - **4♣**: 5620 (lower suit 6) → `5=0=2=6`
        - **4♦**: 6610 → `6=0=1=6`
        - **4♥**: 7510 (higher suit 7) → `7=0=1=5`
        - **4♠**: 5710 (lower suit 7) → `5=0=1=7` *(zooms controls)*
      - **3♦**: 1-1 in unshown suits (2 shapes) *(relay 3♥)*
        - **3♠**: 6511 (higher suit 6) → `6=1=1=5`
        - **3NT**: 5611 (lower suit 6) → `5=1=1=6` *(zooms controls)*
      - **3♥**: 5521 → `5=2=1=5`
      - **3♠**: 5530 → `5=3=0=5`
      - **3NT**: 6520 (higher suit 6) → `6=2=0=5`
      - **4♣**: 5620 (lower suit 6) → `5=2=0=6`
      - **4♦**: 6610 → `6=1=0=6`
      - **4♥**: 7510 (higher suit 7) → `7=1=0=5`
      - **4♠**: 5710 (lower suit 7) → `5=1=0=7` *(zooms controls)*
    - **2NT**: high shortage (4 shapes) *(relay 3♣)*
      - **3♦**: 5431 → `5=1=3=4`
      - **3♥**: 6421 → `6=1=2=4`
      - **3♠**: 6430 → `6=0=3=4`
      - **3NT**: 7420 → `7=0=2=4` *(zooms controls)*
    - **3♣**: even shortage (5422) → `5=2=2=4`
    - **3♦**: 5431 → `5=3=1=4`
    - **3♥**: 6421 → `6=2=1=4`
    - **3♠**: 6430 → `6=3=0=4`
    - **3NT**: 7420 → `7=2=0=4` *(zooms controls)*
  - **2♥**: reverser (5+♣, 4♠) (9 shapes) *(relay 2♠)*
    - **2NT**: high shortage (4 shapes) *(relay 3♣)*
      - **3♦**: 5431 → `4=1=3=5`
      - **3♥**: 6421 → `4=1=2=6`
      - **3♠**: 6430 → `4=0=3=6`
      - **3NT**: 7420 → `4=0=2=7` *(zooms controls)*
    - **3♣**: even shortage (5422) → `4=2=2=5`
    - **3♦**: 5431 → `4=3=1=5`
    - **3♥**: 6421 → `4=2=1=6`
    - **3♠**: 6430 → `4=3=0=6`
    - **3NT**: 7420 → `4=2=0=7` *(zooms controls)*
  - **2♠**: high shortage or 7222 (6 shapes) *(relay 2NT)*
    - **3♣**: 7222 → `7=2=2=2`
    - **3♦**: 5332 → `5=2=3=3`
    - **3♥**: 6331 → `6=1=3=3`
    - **3♠**: 7(32)1 → `7=1=2=3, 7=1=3=2` — Ambiguous 3-2 vs 2-3 in remaining suits
    - **3NT**: 7330 → `7=0=3=3` *(zooms controls)*
  - **2NT**: middle shortage (5 shapes) *(relay 3♣)*
    - **3♦**: 5332 → `5=3=2=3`
    - **3♥**: 6331 → `6=3=1=3`
    - **3♠**: 7(32)1 → `7=2=1=3, 7=3=1=2` — Ambiguous 3-2 vs 2-3 in remaining suits
    - **3NT**: 7330 → `7=3=0=3` *(zooms controls)*
  - **3♣**: even shortage (6322) (3 shapes) *(relay 3♦)*
    - **3♥**: 6322 (low 3-card suit) → `6=2=2=3`
    - **3♠**: 6322 (middle 3-card suit) → `6=2=3=2`
    - **3NT**: 6322 (high 3-card suit) → `6=3=2=2` *(zooms controls)*
  - **3♦**: 5332 → `5=3=3=2`
  - **3♥**: 6331 → `6=3=3=1`
  - **3♠**: 7(32)1 → `7=2=3=1, 7=3=2=1` — Ambiguous 3-2 vs 2-3 in remaining suits
  - **3NT**: 7330 → `7=3=3=0` *(zooms controls)*
- **1♠**: balanced or both reds (52 shapes) *(relay 1NT)*
  - **2♣**: both reds (♥+♦) (36 shapes) *(relay 2♦)*
    - **2♥**: reverser (5+♦, 4♥) (9 shapes) *(relay 2♠)*
      - **2NT**: high shortage (4 shapes) *(relay 3♣)*
        - **3♦**: 5431 → `1=4=5=3`
        - **3♥**: 6421 → `1=4=6=2`
        - **3♠**: 6430 → `0=4=6=3`
        - **3NT**: 7420 → `0=4=7=2` *(zooms controls)*
      - **3♣**: even shortage (5422) → `2=4=5=2`
      - **3♦**: 5431 → `3=4=5=1`
      - **3♥**: 6421 → `2=4=6=1`
      - **3♠**: 6430 → `3=4=6=0`
      - **3NT**: 7420 → `2=4=7=0` *(zooms controls)*
    - **2♠**: long-legged (5+♥, 5+♦) (18 shapes) *(relay 2NT)*
      - **3♣**: high shortage (0-1) (12 shapes) *(relay 3♦)*
        - **3♥**: 5521 → `1=5=5=2`
        - **3♠**: 5530 → `0=5=5=3`
        - **3NT**: 6520 (higher suit 6) → `0=6=5=2`
        - **4♣**: 5620 (lower suit 6) → `0=5=6=2`
        - **4♦**: 6610 → `0=6=6=1`
        - **4♥**: 7510 (higher suit 7) → `0=7=5=1`
        - **4♠**: 5710 (lower suit 7) → `0=5=7=1` *(zooms controls)*
      - **3♦**: 1-1 in unshown suits (2 shapes) *(relay 3♥)*
        - **3♠**: 6511 (higher suit 6) → `1=6=5=1`
        - **3NT**: 5611 (lower suit 6) → `1=5=6=1` *(zooms controls)*
      - **3♥**: 5521 → `2=5=5=1`
      - **3♠**: 5530 → `3=5=5=0`
      - **3NT**: 6520 (higher suit 6) → `2=6=5=0`
      - **4♣**: 5620 (lower suit 6) → `2=5=6=0`
      - **4♦**: 6610 → `1=6=6=0`
      - **4♥**: 7510 (higher suit 7) → `1=7=5=0`
      - **4♠**: 5710 (lower suit 7) → `1=5=7=0` *(zooms controls)*
    - **2NT**: high shortage (4 shapes) *(relay 3♣)*
      - **3♦**: 5431 → `1=5=4=3`
      - **3♥**: 6421 → `1=6=4=2`
      - **3♠**: 6430 → `0=6=4=3`
      - **3NT**: 7420 → `0=7=4=2` *(zooms controls)*
    - **3♣**: even shortage (5422) → `2=5=4=2`
    - **3♦**: 5431 → `3=5=4=1`
    - **3♥**: 6421 → `2=6=4=1`
    - **3♠**: 6430 → `3=6=4=0`
    - **3NT**: 7420 → `2=7=4=0` *(zooms controls)*
  - **2♦**: 4432 same color or 4333 with 4m (6 shapes) *(relay 2♥)*
    - **2♠**: 4333 with 4m (2 shapes) *(relay 2NT)*
      - **3♣**: 3334 → `3=3=3=4`
      - **3♦**: 3343 → `3=3=4=3` *(zooms controls)*
    - **2NT**: 2 spades → `2=4=4=3`
    - **3♣**: 2 clubs → `3=4=4=2`
    - **3♦**: 2 diamonds → `4=3=2=4`
    - **3♥**: 2 hearts → `4=2=3=4` *(zooms controls)*
  - **2♥**: 4432 same rank (4 shapes) *(relay 2♠)*
    - **2NT**: 2 spades → `2=3=4=4`
    - **3♣**: 2 clubs → `4=4=3=2`
    - **3♦**: 2 diamonds → `4=4=2=3`
    - **3♥**: 2 hearts → `3=2=4=4` *(zooms controls)*
  - **2♠**: 4333 with 4M (2 shapes) *(relay 2NT)*
    - **3♣**: 3433 → `3=4=3=3`
    - **3♦**: 4333 → `4=3=3=3` *(zooms controls)*
  - **2NT**: 2 spades → `2=4=3=4`
  - **3♣**: 2 clubs → `4=3=4=2`
  - **3♦**: 2 diamonds → `3=4=2=4`
  - **3♥**: 2 hearts → `4=2=4=3` *(zooms controls)*
- **1NT**: positive with hearts (55 shapes) *(relay 2♣)*
  - **2♦**: also clubs, not reverser (H+C) (27 shapes) *(relay 2♥)*
    - **2♠**: long-legged (5+♥, 5+♣) (18 shapes) *(relay 2NT)*
      - **3♣**: high shortage (0-1) (12 shapes) *(relay 3♦)*
        - **3♥**: 5521 → `1=5=2=5`
        - **3♠**: 5530 → `0=5=3=5`
        - **3NT**: 6520 (higher suit 6) → `0=6=2=5`
        - **4♣**: 5620 (lower suit 6) → `0=5=2=6`
        - **4♦**: 6610 → `0=6=1=6`
        - **4♥**: 7510 (higher suit 7) → `0=7=1=5`
        - **4♠**: 5710 (lower suit 7) → `0=5=1=7` *(zooms controls)*
      - **3♦**: 1-1 in unshown suits (2 shapes) *(relay 3♥)*
        - **3♠**: 6511 (higher suit 6) → `1=6=1=5`
        - **3NT**: 5611 (lower suit 6) → `1=5=1=6` *(zooms controls)*
      - **3♥**: 5521 → `2=5=1=5`
      - **3♠**: 5530 → `3=5=0=5`
      - **3NT**: 6520 (higher suit 6) → `2=6=0=5`
      - **4♣**: 5620 (lower suit 6) → `2=5=0=6`
      - **4♦**: 6610 → `1=6=0=6`
      - **4♥**: 7510 (higher suit 7) → `1=7=0=5`
      - **4♠**: 5710 (lower suit 7) → `1=5=0=7` *(zooms controls)*
    - **2NT**: high shortage (4 shapes) *(relay 3♣)*
      - **3♦**: 5431 → `1=5=3=4`
      - **3♥**: 6421 → `1=6=2=4`
      - **3♠**: 6430 → `0=6=3=4`
      - **3NT**: 7420 → `0=7=2=4` *(zooms controls)*
    - **3♣**: even shortage (5422) → `2=5=2=4`
    - **3♦**: 5431 → `3=5=1=4`
    - **3♥**: 6421 → `2=6=1=4`
    - **3♠**: 6430 → `3=6=0=4`
    - **3NT**: 7420 → `2=7=0=4` *(zooms controls)*
  - **2♥**: reverser (5+♣, 4♥) (9 shapes) *(relay 2♠)*
    - **2NT**: high shortage (4 shapes) *(relay 3♣)*
      - **3♦**: 5431 → `1=4=3=5`
      - **3♥**: 6421 → `1=4=2=6`
      - **3♠**: 6430 → `0=4=3=6`
      - **3NT**: 7420 → `0=4=2=7` *(zooms controls)*
    - **3♣**: even shortage (5422) → `2=4=2=5`
    - **3♦**: 5431 → `3=4=1=5`
    - **3♥**: 6421 → `2=4=1=6`
    - **3♠**: 6430 → `3=4=0=6`
    - **3NT**: 7420 → `2=4=0=7` *(zooms controls)*
  - **2♠**: high shortage or 7222 (6 shapes) *(relay 2NT)*
    - **3♣**: 7222 → `2=7=2=2`
    - **3♦**: 5332 → `2=5=3=3`
    - **3♥**: 6331 → `1=6=3=3`
    - **3♠**: 7(32)1 → `1=7=2=3, 1=7=3=2` — Ambiguous 3-2 vs 2-3 in remaining suits
    - **3NT**: 7330 → `0=7=3=3` *(zooms controls)*
  - **2NT**: middle shortage (5 shapes) *(relay 3♣)*
    - **3♦**: 5332 → `3=5=2=3`
    - **3♥**: 6331 → `3=6=1=3`
    - **3♠**: 7(32)1 → `2=7=1=3, 3=7=1=2` — Ambiguous 3-2 vs 2-3 in remaining suits
    - **3NT**: 7330 → `3=7=0=3` *(zooms controls)*
  - **3♣**: even shortage (6322) (3 shapes) *(relay 3♦)*
    - **3♥**: 6322 (low 3-card suit) → `2=6=2=3`
    - **3♠**: 6322 (middle 3-card suit) → `2=6=3=2`
    - **3NT**: 6322 (high 3-card suit) → `3=6=2=2` *(zooms controls)*
  - **3♦**: 5332 → `3=5=3=2`
  - **3♥**: 6331 → `3=6=3=1`
  - **3♠**: 7(32)1 → `2=7=3=1, 3=7=2=1` — Ambiguous 3-2 vs 2-3 in remaining suits
  - **3NT**: 7330 → `3=7=3=0` *(zooms controls)*
- **2♣**: positive with diamonds (27 shapes) *(relay 2♦)*
  - **2♥**: 3-suiter with both minors (8 shapes) *(relay 2♠)*
    - **2NT**: high shortage (0-1) (4 shapes) *(relay 3♣)*
      - **3♦**: 4441 → `1=4=4=4`
      - **3♥**: 5440 (higher shown suit 5) → `0=4=5=4`
      - **3♠**: 5440 (lower shown suit 5) → `0=4=4=5`
      - **3NT**: 5440 (other unshown suit 5) → `0=5=4=4` *(zooms controls)*
    - **3♣**: 4441 → `4=1=4=4`
    - **3♦**: 5440 (higher shown suit 5) → `4=0=5=4`
    - **3♥**: 5440 (lower shown suit 5) → `4=0=4=5`
    - **3♠**: 5440 (other unshown suit 5) → `5=0=4=4` *(zooms controls)*
  - **2♠**: high shortage or 7222 (6 shapes) *(relay 2NT)*
    - **3♣**: 7222 → `2=2=7=2`
    - **3♦**: 5332 → `2=3=5=3`
    - **3♥**: 6331 → `1=3=6=3`
    - **3♠**: 7(32)1 → `1=2=7=3, 1=3=7=2` — Ambiguous 3-2 vs 2-3 in remaining suits
    - **3NT**: 7330 → `0=3=7=3` *(zooms controls)*
  - **2NT**: middle shortage (5 shapes) *(relay 3♣)*
    - **3♦**: 5332 → `3=2=5=3`
    - **3♥**: 6331 → `3=1=6=3`
    - **3♠**: 7(32)1 → `2=1=7=3, 3=1=7=2` — Ambiguous 3-2 vs 2-3 in remaining suits
    - **3NT**: 7330 → `3=0=7=3` *(zooms controls)*
  - **3♣**: even shortage (6322) (3 shapes) *(relay 3♦)*
    - **3♥**: 6322 (low 3-card suit) → `2=2=6=3`
    - **3♠**: 6322 (middle 3-card suit) → `2=3=6=2`
    - **3NT**: 6322 (high 3-card suit) → `3=2=6=2` *(zooms controls)*
  - **3♦**: 5332 → `3=3=5=2`
  - **3♥**: 6331 → `3=3=6=1`
  - **3♠**: 7(32)1 → `2=3=7=1, 3=2=7=1` — Ambiguous 3-2 vs 2-3 in remaining suits
  - **3NT**: 7330 → `3=3=7=0` *(zooms controls)*
- **2♦**: 1-suited clubs (19 shapes) *(relay 2♥)*
  - **2♠**: high shortage or 7222 (6 shapes) *(relay 2NT)*
    - **3♣**: 7222 → `2=2=2=7`
    - **3♦**: 5332 → `2=3=3=5`
    - **3♥**: 6331 → `1=3=3=6`
    - **3♠**: 7(32)1 → `1=2=3=7, 1=3=2=7` — Ambiguous 3-2 vs 2-3 in remaining suits
    - **3NT**: 7330 → `0=3=3=7` *(zooms controls)*
  - **2NT**: middle shortage (5 shapes) *(relay 3♣)*
    - **3♦**: 5332 → `3=2=3=5`
    - **3♥**: 6331 → `3=1=3=6`
    - **3♠**: 7(32)1 → `2=1=3=7, 3=1=2=7` — Ambiguous 3-2 vs 2-3 in remaining suits
    - **3NT**: 7330 → `3=0=3=7` *(zooms controls)*
  - **3♣**: even shortage (6322) (3 shapes) *(relay 3♦)*
    - **3♥**: 6322 (low 3-card suit) → `2=2=3=6`
    - **3♠**: 6322 (middle 3-card suit) → `2=3=2=6`
    - **3NT**: 6322 (high 3-card suit) → `3=2=2=6` *(zooms controls)*
  - **3♦**: 5332 → `3=3=2=5`
  - **3♥**: 6331 → `3=3=1=6`
  - **3♠**: 7(32)1 → `2=3=1=7, 3=2=1=7` — Ambiguous 3-2 vs 2-3 in remaining suits
  - **3NT**: 7330 → `3=3=0=7` *(zooms controls)*
- **2♥**: reverser (5+♣, 4♦) (9 shapes) *(relay 2♠)*
  - **2NT**: high shortage (4 shapes) *(relay 3♣)*
    - **3♦**: 5431 → `1=3=4=5`
    - **3♥**: 6421 → `1=2=4=6`
    - **3♠**: 6430 → `0=3=4=6`
    - **3NT**: 7420 → `0=2=4=7` *(zooms controls)*
  - **3♣**: even shortage (5422) → `2=2=4=5`
  - **3♦**: 5431 → `3=1=4=5`
  - **3♥**: 6421 → `2=1=4=6`
  - **3♠**: 6430 → `3=0=4=6`
  - **3NT**: 7420 → `2=0=4=7` *(zooms controls)*
- **2♠**: long-legged (5+♦, 5+♣) (18 shapes) *(relay 2NT)*
  - **3♣**: high shortage (0-1) (12 shapes) *(relay 3♦)*
    - **3♥**: 5521 → `1=2=5=5`
    - **3♠**: 5530 → `0=3=5=5`
    - **3NT**: 6520 (higher suit 6) → `0=2=6=5`
    - **4♣**: 5620 (lower suit 6) → `0=2=5=6`
    - **4♦**: 6610 → `0=1=6=6`
    - **4♥**: 7510 (higher suit 7) → `0=1=7=5`
    - **4♠**: 5710 (lower suit 7) → `0=1=5=7` *(zooms controls)*
  - **3♦**: 1-1 in unshown suits (2 shapes) *(relay 3♥)*
    - **3♠**: 6511 (higher suit 6) → `1=1=6=5`
    - **3NT**: 5611 (lower suit 6) → `1=1=5=6` *(zooms controls)*
  - **3♥**: 5521 → `2=1=5=5`
  - **3♠**: 5530 → `3=0=5=5`
  - **3NT**: 6520 (higher suit 6) → `2=0=6=5`
  - **4♣**: 5620 (lower suit 6) → `2=0=5=6`
  - **4♦**: 6610 → `1=0=6=6`
  - **4♥**: 7510 (higher suit 7) → `1=0=7=5`
  - **4♠**: 5710 (lower suit 7) → `1=0=5=7` *(zooms controls)*
- **2NT**: high shortage (4 shapes) *(relay 3♣)*
  - **3♦**: 5431 → `1=3=5=4`
  - **3♥**: 6421 → `1=2=6=4`
  - **3♠**: 6430 → `0=3=6=4`
  - **3NT**: 7420 → `0=2=7=4` *(zooms controls)*
- **3♣**: even shortage (5422) → `2=2=5=4`
- **3♦**: 5431 → `3=1=5=4`
- **3♥**: 6421 → `2=1=6=4`
- **3♠**: 6430 → `3=0=6=4`
- **3NT**: 7420 → `2=0=7=4` *(zooms controls)*
