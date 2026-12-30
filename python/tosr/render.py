"""Generators derived from the single-source-of-truth TOSR RelayNode.

Produces:
- `SYSTEM_NOTES.md`  : Complete Markdown system notes generated from the algebra
- `tosr-trainer.html`: Self-contained interactive HTML trainer + explorer
"""

from __future__ import annotations

import json
from collections import Counter
from pathlib import Path

from tosr.algebra import (
    AuctionOutcome,
    Bid,
    Context,
    RelayIndex,
    RelayNode,
    UNIVERSE,
    format_shape,
    next_relay,
)
from tosr.system import TOSR_SYSTEM


def _classify_outcome(o: AuctionOutcome) -> str:
    tags = o.context.tags
    if "balanced" in tags:
        return "Balanced"
    if "3-suiter" in tags:
        return "3-Suiter"
    if "long_legged" in tags:
        return "2-Suiter (5-5+)"
    if "reverser" in tags:
        return "2-Suiter (Reverser)"
    if "normal" in tags:
        return "2-Suiter (Normal)"
    if "1-suiter" in tags:
        return "1-Suiter"
    return "Other"


def _coverage_stats(index: RelayIndex) -> dict:
    unrep = index.unrepresentable_shapes()
    amb = index.ambiguous_outcomes()
    covered = UNIVERSE - unrep
    unrep_by_pattern = Counter(tuple(sorted(sh, reverse=True)) for sh in unrep)
    by_category = Counter(_classify_outcome(o) for o in index.outcomes)
    return {
        "total_shapes": len(UNIVERSE),
        "covered_shapes": len(covered),
        "unrepresentable_count": len(unrep),
        "terminal_auctions": len(index.outcomes),
        "ambiguous_outcomes": len(amb),
        "ambiguous_shapes": sum(len(o.shapes) for o in amb),
        "unrep_by_pattern": sorted(unrep_by_pattern.items(), key=lambda x: (-x[1], x[0])),
        "by_category": dict(sorted(by_category.items())),
    }


def _render_tree_md(
    node: RelayNode,
    ctx: Context,
    start_bid: Bid,
    depth: int = 0,
    include_relay: bool = False,
    last_bid: Bid | None = None,
    lines: list[str] | None = None,
) -> list[str]:
    if lines is None:
        lines = []
    cur_ctx = node.eval_ctx(ctx)
    cur_bid = start_bid
    if not node.branches and node.zoom is None:
        return lines

    if include_relay and not node.skip_relay and last_bid is not None:
        r = next_relay(last_bid)
        cur_bid = r.step(1)

    indent = "  " * depth
    step_idx = 0
    for branch in node.branches:
        b = cur_bid.step(step_idx)
        b_ctx = branch.eval_ctx(cur_ctx)
        count = len(b_ctx.knowledge.shapes)
        if not branch.branches and branch.zoom is None:
            shapes_str = ", ".join(format_shape(s) for s in sorted(b_ctx.knowledge.shapes))
            extra = " *(zooms controls)*" if branch.is_zoom_controls else ""
            if branch.note:
                extra += f" — {branch.note}"
            lines.append(f"{indent}- **{b}**: {branch.label} → `{shapes_str}`{extra}")
        else:
            relay_note = ""
            if not branch.skip_relay:
                relay_note = f" *(relay {next_relay(b)})*"
            lines.append(f"{indent}- **{b}**: {branch.label} ({count} shapes){relay_note}")
            _render_tree_md(
                branch,
                cur_ctx,
                b.step(1),
                depth=depth + 1,
                include_relay=True,
                last_bid=b,
                lines=lines,
            )
        step_idx += 1

    if node.zoom is not None:
        zoom_start = cur_bid.step(step_idx)
        _render_tree_md(
            node.zoom,
            cur_ctx,
            zoom_start,
            depth=depth,
            include_relay=False,
            last_bid=last_bid,
            lines=lines,
        )
    return lines


def generate_system_notes_md(root: RelayNode = TOSR_SYSTEM) -> str:
    index = RelayIndex.build(root)
    stats = _coverage_stats(index)

    lines: list[str] = [
        "# Homebrew TOSR Strong 1♣ Positive Responses",
        "",
        "*Automatically generated from the single-source-of-truth relay algebra in* "
        "[`tosr/system.py`](tosr/system.py) *(derived from `michael-tosr-writerup.pdf`).*",
        "",
        "## Scope & Meta Rules",
        "",
        "- **Scope**: Uncontested positive responses (non-`1♦`) to a strong `1♣` opening "
        "(8+ HCP and 2+ AK controls, where A=2, K=1).",
        "- **Meta Rule 1 (3NT / 6NT)**: `3NT` and `6NT` by the `1♣` opener are never a relay; "
        "they are to play. When the cheapest relay would be `3NT` or `6NT`, opener relays with "
        "`4♣` or `7♣` instead.",
        "- **Meta Rule 2 (4♦ Flag)**: A skip to `4♦` by opener is usually the transfer signoff "
        "flag (responder bids `4♥` for pass/correct), except when `4♦` is the cheapest relay "
        "or the 4th keycard ask.",
        "- **Zooming**: When a question has a fixed number of answers, the final answer is "
        "implicit and immediately zooms into the next question at the next step.",
        "- **After Exact Shape**: At or below `3♠`, the cheapest step asks for controls "
        "(starting at 2). Skipping controls breaks to keycard in suit length order "
        "(ties broken high-to-low). Over a control response at `3NT` or below, the cheapest "
        "step begins normal Denial Cue Bidding (DCB).",
        "",
        "## Coverage Audit (All 560 Exact Bridge Shapes)",
        "",
        f"| Metric | Value |",
        f"| :--- | ---: |",
        f"| Total exact shapes (`s+h+d+c = 13`) | {stats['total_shapes']} |",
        f"| Covered shapes | {stats['covered_shapes']} |",
        f"| Unrepresentable shapes | {stats['unrepresentable_count']} |",
        f"| Terminal shape-showing auctions | {stats['terminal_auctions']} |",
        f"| Overlapping shapes (bugs) | {len(index.overlapping_shapes())} |",
        f"| Ambiguous outcomes (`7(32)1`) | {stats['ambiguous_outcomes']} ({stats['ambiguous_shapes']} shapes) |",
        "",
        "### Auctions by Hand Category",
        "",
        "| Category | Terminal Auctions |",
        "| :--- | ---: |",
    ]
    for cat, cnt in stats["by_category"].items():
        lines.append(f"| {cat} | {cnt} |")

    lines.extend([
        "",
        "### Unrepresentable Patterns",
        "",
        "Every shape below is intentionally excluded from the structure (bid as a nearby "
        "pattern such as `7321` or `6421` per the writeup):",
        "",
        "- **8+ card suits**: cannot be shown in the 1-/2-suiter tables.",
        "- **`7411`** (4 suits × 6 arrangements = 24 shapes): excluded to save space on `5422`.",
        "- **`7600`** (8 shapes): the `5+/5+` table stops at `7510` / `5710`.",
        "",
        "### Ambiguous Outcomes (`7321` / `7231`)",
        "",
        "In the 1-suiter table, `3♠` shows `7(32)1` without resolving which side suit is the "
        "3-card suit and which is the 2-card suit:",
        "",
        "| Auction | Possible Shapes |",
        "| :--- | :--- |",
    ])
    for o in sorted(index.ambiguous_outcomes(), key=lambda x: x.bids):
        shs = ", ".join(f"`{format_shape(s)}`" for s in sorted(o.shapes))
        lines.append(f"| `{o.format_auction()}` | {shs} |")

    lines.extend([
        "",
        "## First-Round Positive Summary",
        "",
        "| Response | Meaning |",
        "| :--- | :--- |",
        "| `1♥` | Spades positive (1-suiter ♠, 2-suiter ♠+X, or 3-suiter both majors) |",
        "| `1♠` | Balanced (`4432` or `4333`) or both red suits (`♥+♦`) |",
        "| `1NT` | Hearts positive (1-suiter ♥ or 2-suiter ♥+♣) |",
        "| `2♣` | Diamonds positive (1-suiter ♦ or 3-suiter both minors) |",
        "| `2♦` | Clubs 1-suiter |",
        "| `2♥` | Both minors reverser (`5+♣, 4♦`) |",
        "| `2♠` | Both minors long-legged (`5+♣, 5+♦`) |",
        "| `2NT+` | Both minors normal (`5+♦, 4♣`), zoomed to shortage/shape |",
        "",
        "## Complete Generated Relay Tree",
        "",
        "> Every line below is expanded directly from `TOSR_SYSTEM` by running `zoom_to` "
        "and `next_relay` step arithmetic.",
        "",
    ])
    lines.extend(_render_tree_md(root, Context(), Bid(1, 2)))
    return "\n".join(lines) + "\n"


def _build_trainer_data(root: RelayNode) -> dict:
    index = RelayIndex.build(root)
    stats = _coverage_stats(index)
    outcomes_data = []
    for o in index.outcomes:
        outcomes_data.append({
            "bids": [str(b) for b in o.bids],
            "bidsAscii": [b.ascii() for b in o.bids],
            "auction": o.format_auction(),
            "shapes": [format_shape(s) for s in sorted(o.shapes)],
            "labels": list(o.labels),
            "category": _classify_outcome(o),
            "note": o.note,
            "zoomControls": o.is_zoom_controls,
        })
    unrep = [format_shape(s) for s in sorted(index.unrepresentable_shapes())]
    return {
        "stats": {
            "totalShapes": stats["total_shapes"],
            "coveredShapes": stats["covered_shapes"],
            "unrepresentableCount": stats["unrepresentable_count"],
            "terminalAuctions": stats["terminal_auctions"],
            "ambiguousOutcomes": stats["ambiguous_outcomes"],
            "ambiguousShapes": stats["ambiguous_shapes"],
            "byCategory": stats["by_category"],
            "unrepByPattern": [
                {"pattern": "-".join(str(x) for x in pat), "count": cnt}
                for pat, cnt in stats["unrep_by_pattern"]
            ],
        },
        "outcomes": outcomes_data,
        "unrepresentable": unrep,
    }


def generate_trainer_html(root: RelayNode = TOSR_SYSTEM) -> str:
    data_json = json.dumps(_build_trainer_data(root), ensure_ascii=False)
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>TOSR Relay Trainer &amp; Explorer</title>
<style>
  :root {{
    --bg: #0f172a;
    --panel: #1e293b;
    --panel-alt: #0b1220;
    --border: #334155;
    --text: #e2e8f0;
    --muted: #94a3b8;
    --accent: #38bdf8;
    --accent-dim: rgba(56, 189, 248, 0.14);
    --good: #34d399;
    --good-bg: rgba(52, 211, 153, 0.12);
    --bad: #f87171;
    --bad-bg: rgba(248, 113, 113, 0.12);
    --warn: #fbbf24;
    --spade: #e2e8f0;
    --heart: #fb7185;
    --diamond: #fbbf24;
    --club: #4ade80;
  }}
  * {{ box-sizing: border-box; }}
  body {{
    margin: 0;
    font-family: ui-sans-serif, system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
    background: var(--bg);
    color: var(--text);
    line-height: 1.5;
  }}
  .wrap {{
    max-width: 980px;
    margin: 0 auto;
    padding: 20px 16px 48px;
  }}
  header {{
    display: flex;
    flex-wrap: wrap;
    justify-content: space-between;
    align-items: baseline;
    gap: 12px;
    border-bottom: 1px solid var(--border);
    padding-bottom: 14px;
    margin-bottom: 18px;
  }}
  header h1 {{
    margin: 0;
    font-size: 1.45rem;
    letter-spacing: -0.01em;
  }}
  header .sub {{
    color: var(--muted);
    font-size: 0.9rem;
  }}
  nav {{
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
    margin-bottom: 18px;
  }}
  nav button {{
    background: var(--panel);
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 8px 14px;
    font-size: 0.92rem;
    cursor: pointer;
    transition: border-color 0.15s, background 0.15s;
  }}
  nav button.active {{
    background: var(--accent-dim);
    border-color: var(--accent);
    color: #fff;
    font-weight: 600;
  }}
  .card {{
    background: var(--panel);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 18px;
    margin-bottom: 16px;
  }}
  .row {{
    display: flex;
    flex-wrap: wrap;
    gap: 10px;
    align-items: center;
  }}
  .shape-big {{
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 1.9rem;
    font-weight: 700;
    letter-spacing: 0.04em;
    display: flex;
    gap: 14px;
    flex-wrap: wrap;
    margin: 12px 0;
  }}
  .suit-pill {{
    background: var(--panel-alt);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 6px 12px;
    display: inline-flex;
    align-items: center;
    gap: 6px;
  }}
  .s-S {{ color: var(--spade); }}
  .s-H {{ color: var(--heart); }}
  .s-D {{ color: var(--diamond); }}
  .s-C {{ color: var(--club); }}
  .auction-display {{
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 1.25rem;
    background: var(--panel-alt);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 10px 14px;
    margin: 12px 0;
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
    align-items: center;
  }}
  .bid-chip {{
    padding: 3px 8px;
    border-radius: 6px;
    background: #1e293b;
    border: 1px solid var(--border);
    font-weight: 600;
  }}
  .bid-chip.opener {{
    opacity: 0.7;
    font-weight: 400;
  }}
  input[type="text"], select {{
    background: var(--panel-alt);
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 9px 12px;
    font-size: 0.95rem;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  }}
  input[type="text"]:focus, select:focus {{
    outline: none;
    border-color: var(--accent);
  }}
  button.primary {{
    background: var(--accent);
    color: #082f49;
    border: none;
    border-radius: 8px;
    padding: 9px 16px;
    font-weight: 700;
    font-size: 0.92rem;
    cursor: pointer;
  }}
  button.ghost {{
    background: transparent;
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 8px 13px;
    font-size: 0.9rem;
    cursor: pointer;
  }}
  .feedback {{
    margin-top: 14px;
    padding: 12px 14px;
    border-radius: 8px;
    border: 1px solid var(--border);
  }}
  .feedback.good {{
    background: var(--good-bg);
    border-color: var(--good);
  }}
  .feedback.bad {{
    background: var(--bad-bg);
    border-color: var(--bad);
  }}
  .step-list {{
    margin: 8px 0 0;
    padding-left: 18px;
    color: var(--muted);
    font-size: 0.9rem;
  }}
  .step-list li strong {{ color: var(--text); }}
  .badge {{
    display: inline-block;
    font-size: 0.78rem;
    padding: 2px 8px;
    border-radius: 999px;
    background: var(--accent-dim);
    color: var(--accent);
    border: 1px solid rgba(56, 189, 248, 0.35);
    margin-left: 6px;
  }}
  .stats-grid {{
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
    gap: 10px;
    margin-bottom: 14px;
  }}
  .stat-box {{
    background: var(--panel-alt);
    border: 1px solid var(--border);
    border-radius: 10px;
    padding: 12px;
  }}
  .stat-box .num {{
    font-size: 1.55rem;
    font-weight: 700;
    color: var(--accent);
  }}
  .stat-box .lbl {{
    font-size: 0.8rem;
    color: var(--muted);
  }}
  table {{
    width: 100%;
    border-collapse: collapse;
    font-size: 0.9rem;
    margin-top: 8px;
  }}
  th, td {{
    text-align: left;
    padding: 7px 10px;
    border-bottom: 1px solid var(--border);
  }}
  th {{ color: var(--muted); font-weight: 600; }}
  .muted {{ color: var(--muted); font-size: 0.88rem; }}
  .score {{ margin-left: auto; font-size: 0.88rem; color: var(--muted); }}
  .hidden {{ display: none; }}
  .choices {{
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
    gap: 8px;
    margin-top: 12px;
  }}
  .choices button {{
    background: var(--panel-alt);
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 10px;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 1rem;
    cursor: pointer;
    text-align: center;
  }}
  .choices button:hover {{ border-color: var(--accent); }}
  .shape-chip {{
    display: inline-block;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 0.82rem;
    background: var(--panel-alt);
    border: 1px solid var(--border);
    border-radius: 6px;
    padding: 2px 7px;
    margin: 2px;
  }}
</style>
</head>
<body>
<div class="wrap">
  <header>
    <div>
      <h1>TOSR Strong 1♣ Relay Trainer</h1>
      <div class="sub">Generated directly from the finite-set relay algebra (all 560 bridge shapes verified)</div>
    </div>
  </header>

  <nav id="tabs">
    <button data-tab="shape2bid" class="active">Shape → Bid</button>
    <button data-tab="bid2shape">Auction → Shape</button>
    <button data-tab="explorer">Explorer</button>
    <button data-tab="audit">560-Shape Audit</button>
  </nav>

  <!-- TAB 1: SHAPE -> BID -->
  <section id="tab-shape2bid" class="card">
    <div class="row">
      <label class="muted">Filter:
        <select id="s2b-filter">
          <option value="ALL">All categories</option>
          <option value="Balanced">Balanced (4432 / 4333)</option>
          <option value="1-Suiter">1-Suiter</option>
          <option value="2-Suiter (Normal)">2-Suiter (Normal)</option>
          <option value="2-Suiter (Reverser)">2-Suiter (Reverser)</option>
          <option value="2-Suiter (5-5+)">2-Suiter (5-5+)</option>
          <option value="3-Suiter">3-Suiter</option>
        </select>
      </label>
      <button class="ghost" id="s2b-next">New Shape</button>
      <span class="score" id="s2b-score">Score: 0 / 0</span>
    </div>

    <div id="s2b-shape" class="shape-big"></div>
    <p class="muted">Partner opened <strong>1♣</strong> (strong). Enter the full auction (e.g. <code>1c 1h 1s 3d</code>) or just your bids (<code>1h 3d</code>):</p>
    <div class="row">
      <input type="text" id="s2b-input" placeholder="e.g. 1c 1h 1s 3d" style="flex:1; min-width:220px;" />
      <button class="primary" id="s2b-check">Check</button>
      <button class="ghost" id="s2b-reveal">Show Answer</button>
    </div>
    <div id="s2b-feedback"></div>
  </section>

  <!-- TAB 2: AUCTION -> SHAPE -->
  <section id="tab-bid2shape" class="card hidden">
    <div class="row">
      <label class="muted">Filter:
        <select id="b2s-filter">
          <option value="ALL">All categories</option>
          <option value="Balanced">Balanced (4432 / 4333)</option>
          <option value="1-Suiter">1-Suiter</option>
          <option value="2-Suiter (Normal)">2-Suiter (Normal)</option>
          <option value="2-Suiter (Reverser)">2-Suiter (Reverser)</option>
          <option value="2-Suiter (5-5+)">2-Suiter (5-5+)</option>
          <option value="3-Suiter">3-Suiter</option>
        </select>
      </label>
      <button class="ghost" id="b2s-next">New Auction</button>
      <span class="score" id="b2s-score">Score: 0 / 0</span>
    </div>

    <div id="b2s-auction" class="auction-display"></div>
    <p class="muted">What exact shape (<code>S=H=D=C</code>) has responder shown? Pick an option or type it:</p>
    <div class="choices" id="b2s-choices"></div>
    <div class="row" style="margin-top:12px;">
      <input type="text" id="b2s-input" placeholder="e.g. 5=2=3=3" style="width:180px;" />
      <button class="primary" id="b2s-check">Check</button>
      <button class="ghost" id="b2s-reveal">Reveal</button>
    </div>
    <div id="b2s-feedback"></div>
  </section>

  <!-- TAB 3: EXPLORER -->
  <section id="tab-explorer" class="card hidden">
    <div class="row">
      <input type="text" id="exp-query" placeholder="Shape (e.g. 5=4=3=1) OR auction prefix (e.g. 1c 1h 1s 1nt)" style="flex:1; min-width:260px;" />
      <button class="primary" id="exp-go">Lookup</button>
    </div>
    <p class="muted" style="margin-top:8px;">Try: <code>5=4=3=1</code>, <code>4=2=4=3</code>, <code>1c 1h 1s 1nt 2c</code>, <code>1c 1s 1nt 2d</code>, or <code>7=4=1=1</code>.</p>
    <div id="exp-result"></div>
  </section>

  <!-- TAB 4: AUDIT -->
  <section id="tab-audit" class="card hidden">
    <div class="stats-grid" id="audit-stats"></div>
    <div id="audit-tables"></div>
  </section>
</div>

<script>
const DATA = {data_json};

function normBid(tok) {{
  let s = tok.trim().toUpperCase().replace("♣","C").replace("♦","D").replace("♥","H").replace("♠","S");
  if (s.endsWith("N")) s += "T";
  return s;
}}
function prettyBid(ascii) {{
  return ascii.replace("C","♣").replace("D","♦").replace("H","♥").replace("S","♠");
}}
function normShape(s) {{
  return s.trim().replace(/[\\s\\-,./]+/g, "=");
}}
function renderShapePills(shapeStr) {{
  const parts = shapeStr.split("=");
  const suits = [["S","♠"],["H","♥"],["D","♦"],["C","♣"]];
  return parts.map((n, i) => `<span class="suit-pill s-${{suits[i][0]}}">${{suits[i][1]}} ${{n}}</span>`).join("");
}}
function renderAuctionChips(bids) {{
  return bids.map((b, i) => `<span class="bid-chip ${{i % 2 === 0 ? "opener" : ""}}">${{b}}</span>`).join("");
}}
function formatMeaning(o) {{
  let html = `<ul class="step-list">`;
  o.labels.forEach(l => {{ html += `<li>${{l}}</li>`; }});
  html += `</ul>`;
  if (o.zoomControls) html += `<div class="muted" style="margin-top:6px;">⚡ Final step zooms straight into <strong>controls</strong> (2, 3, 4, …).</div>`;
  if (o.note) html += `<div class="muted" style="margin-top:4px; color:var(--warn);">Note: ${{o.note}}</div>`;
  return html;
}}
function pickRandom(arr) {{
  return arr[Math.floor(Math.random() * arr.length)];
}}
function filteredOutcomes(filterId) {{
  const val = document.getElementById(filterId).value;
  if (val === "ALL") return DATA.outcomes;
  return DATA.outcomes.filter(o => o.category === val);
}}

// Tabs
document.querySelectorAll("#tabs button").forEach(btn => {{
  btn.addEventListener("click", () => {{
    document.querySelectorAll("#tabs button").forEach(b => b.classList.remove("active"));
    btn.classList.add("active");
    const target = btn.dataset.tab;
    ["shape2bid","bid2shape","explorer","audit"].forEach(t => {{
      document.getElementById("tab-" + t).classList.toggle("hidden", t !== target);
    }});
  }});
}});

// Mode 1: Shape -> Bid
let s2bCur = null, s2bShape = null, s2bRight = 0, s2bTotal = 0;
function s2bNew() {{
  const pool = filteredOutcomes("s2b-filter");
  s2bCur = pickRandom(pool);
  s2bShape = pickRandom(s2bCur.shapes);
  document.getElementById("s2b-shape").innerHTML = renderShapePills(s2bShape);
  document.getElementById("s2b-input").value = "";
  document.getElementById("s2b-feedback").innerHTML = "";
}}
function s2bCheck(revealOnly=false) {{
  const raw = document.getElementById("s2b-input").value.trim();
  const toks = raw ? raw.split(/[\\s\\-]+/).map(normBid).filter(Boolean) : [];
  const fullAns = s2bCur.bidsAscii;
  const respAns = fullAns.filter((_, i) => i % 2 === 1);
  const ok = !revealOnly && (
    (toks.length === fullAns.length && toks.every((t,i) => t === fullAns[i])) ||
    (toks.length === respAns.length && toks.every((t,i) => t === respAns[i]))
  );
  if (!revealOnly) {{
    s2bTotal++;
    if (ok) s2bRight++;
    document.getElementById("s2b-score").textContent = `Score: ${{s2bRight}} / ${{s2bTotal}}`;
  }}
  const cls = revealOnly ? "" : (ok ? "good" : "bad");
  const head = revealOnly
    ? `<strong>System auction:</strong>`
    : (ok ? `<strong>✓ Exact match!</strong>` : `<strong>✗ Not quite.</strong> You entered <code>${{toks.map(prettyBid).join(" - ") || "(empty)"}}</code>.`);
  document.getElementById("s2b-feedback").innerHTML =
    `<div class="feedback ${{cls}}">${{head}}<span class="badge">${{s2bCur.category}}</span>` +
    `<div class="auction-display">${{renderAuctionChips(s2bCur.bids)}}</div>` +
    formatMeaning(s2bCur) + `</div>`;
}}
document.getElementById("s2b-next").addEventListener("click", s2bNew);
document.getElementById("s2b-filter").addEventListener("change", s2bNew);
document.getElementById("s2b-check").addEventListener("click", () => s2bCheck(false));
document.getElementById("s2b-reveal").addEventListener("click", () => s2bCheck(true));
document.getElementById("s2b-input").addEventListener("keydown", e => {{ if (e.key === "Enter") s2bCheck(false); }});

// Mode 2: Auction -> Shape
let b2sCur = null, b2sRight = 0, b2sTotal = 0;
function b2sNew() {{
  const pool = filteredOutcomes("b2s-filter");
  b2sCur = pickRandom(pool);
  document.getElementById("b2s-auction").innerHTML = renderAuctionChips(b2sCur.bids);
  document.getElementById("b2s-input").value = "";
  document.getElementById("b2s-feedback").innerHTML = "";
  const correctLabel = b2sCur.shapes.join(" or ");
  const distractors = new Set([correctLabel]);
  while (distractors.size < 4) {{
    const d = pickRandom(pool).shapes.join(" or ");
    distractors.add(d);
  }}
  const opts = Array.from(distractors).sort(() => Math.random() - 0.5);
  document.getElementById("b2s-choices").innerHTML = opts
    .map(lbl => `<button data-ans="${{lbl}}">${{lbl}}</button>`).join("");
  document.querySelectorAll("#b2s-choices button").forEach(btn => {{
    btn.addEventListener("click", () => b2sCheck(btn.dataset.ans, false));
  }});
}}
function b2sCheck(val, revealOnly=false) {{
  const typed = normShape(val);
  const ok = !revealOnly && (
    b2sCur.shapes.includes(typed) ||
    val === b2sCur.shapes.join(" or ")
  );
  if (!revealOnly) {{
    b2sTotal++;
    if (ok) b2sRight++;
    document.getElementById("b2s-score").textContent = `Score: ${{b2sRight}} / ${{b2sTotal}}`;
  }}
  const cls = revealOnly ? "" : (ok ? "good" : "bad");
  const head = revealOnly
    ? `<strong>Answer:</strong> <code>${{b2sCur.shapes.join(" or ")}}</code>`
    : (ok ? `<strong>✓ Correct!</strong>` : `<strong>✗ Not quite.</strong> Expected <code>${{b2sCur.shapes.join(" or ")}}</code>.`);
  document.getElementById("b2s-feedback").innerHTML =
    `<div class="feedback ${{cls}}">${{head}}<span class="badge">${{b2sCur.category}}</span>` +
    formatMeaning(b2sCur) + `</div>`;
}}
document.getElementById("b2s-next").addEventListener("click", b2sNew);
document.getElementById("b2s-filter").addEventListener("change", b2sNew);
document.getElementById("b2s-check").addEventListener("click", () => b2sCheck(document.getElementById("b2s-input").value, false));
document.getElementById("b2s-reveal").addEventListener("click", () => b2sCheck("", true));
document.getElementById("b2s-input").addEventListener("keydown", e => {{ if (e.key === "Enter") b2sCheck(e.target.value, false); }});

// Mode 3: Explorer
function runExplorer() {{
  const raw = document.getElementById("exp-query").value.trim();
  const out = document.getElementById("exp-result");
  if (!raw) {{ out.innerHTML = ""; return; }}
  // Shape lookup?
  const shapeCand = normShape(raw);
  if (/^\\d+=\\d+=\\d+=\\d+$/.test(shapeCand)) {{
    const nums = shapeCand.split("=").map(Number);
    if (nums.reduce((a,b)=>a+b,0) !== 13) {{
      out.innerHTML = `<div class="feedback bad">Shape sums to ${{nums.reduce((a,b)=>a+b,0)}}, not 13.</div>`;
      return;
    }}
    const match = DATA.outcomes.find(o => o.shapes.includes(shapeCand));
    if (!match) {{
      const isUnrep = DATA.unrepresentable.includes(shapeCand);
      out.innerHTML = `<div class="feedback bad"><strong>${{shapeCand}}</strong> is ${{isUnrep ? "unrepresentable in the system (8+ card suit, 7411, or 7600 — substitute a nearby shape such as 7321 or 6421)." : "not found."}}</div>`;
      return;
    }}
    out.innerHTML = `<div class="feedback good"><div class="shape-big">${{renderShapePills(shapeCand)}}</div>` +
      `<span class="badge">${{match.category}}</span>` +
      `<div class="auction-display">${{renderAuctionChips(match.bids)}}</div>` +
      formatMeaning(match) + `</div>`;
    return;
  }}
  // Auction prefix lookup
  const toks = raw.split(/[\\s\\-]+/).map(normBid).filter(Boolean);
  const matches = DATA.outcomes.filter(o =>
    o.bidsAscii.length >= toks.length && toks.every((t,i) => o.bidsAscii[i] === t)
  );
  if (!matches.length) {{
    out.innerHTML = `<div class="feedback bad">No systemic auctions start with <code>${{toks.map(prettyBid).join(" - ")}}</code>.</div>`;
    return;
  }}
  const allShapes = Array.from(new Set(matches.flatMap(o => o.shapes))).sort();
  let html = `<div class="feedback"><strong>${{toks.map(prettyBid).join(" - ")}}</strong> — ${{allShapes.length}} possible shape(s) across ${{matches.length}} terminal auction(s):`;
  if (matches.length === 1) {{
    html += `<span class="badge">${{matches[0].category}}</span>` + formatMeaning(matches[0]);
  }}
  html += `<div style="margin-top:10px; max-height:220px; overflow:auto;">` +
    allShapes.map(s => `<span class="shape-chip">${{s}}</span>`).join("") + `</div></div>`;
  out.innerHTML = html;
}}
document.getElementById("exp-go").addEventListener("click", runExplorer);
document.getElementById("exp-query").addEventListener("keydown", e => {{ if (e.key === "Enter") runExplorer(); }});

// Mode 4: Audit
function renderAudit() {{
  const s = DATA.stats;
  document.getElementById("audit-stats").innerHTML = `
    <div class="stat-box"><div class="num">${{s.totalShapes}}</div><div class="lbl">Total shapes (13 cards)</div></div>
    <div class="stat-box"><div class="num">${{s.coveredShapes}}</div><div class="lbl">Covered shapes</div></div>
    <div class="stat-box"><div class="num">${{s.terminalAuctions}}</div><div class="lbl">Terminal auctions</div></div>
    <div class="stat-box"><div class="num">${{s.ambiguousOutcomes}}</div><div class="lbl">Ambiguous 7(32)1 nodes</div></div>
    <div class="stat-box"><div class="num">${{s.unrepresentableCount}}</div><div class="lbl">Unrepresentable (8+, 7411, 7600)</div></div>
  `;
  const catRows = Object.entries(s.byCategory)
    .map(([k,v]) => `<tr><td>${{k}}</td><td>${{v}}</td></tr>`).join("");
  const unrepRows = s.unrepByPattern
    .map(p => `<tr><td><code>${{p.pattern}}</code></td><td>${{p.count}}</td></tr>`).join("");
  document.getElementById("audit-tables").innerHTML = `
    <h3>Terminal Auctions by Category</h3>
    <table><thead><tr><th>Category</th><th>Auctions</th></tr></thead><tbody>${{catRows}}</tbody></table>
    <h3 style="margin-top:18px;">Unrepresentable Patterns</h3>
    <table><thead><tr><th>Pattern</th><th>Shapes</th></tr></thead><tbody>${{unrepRows}}</tbody></table>
  `;
}}

s2bNew();
b2sNew();
renderAudit();
</script>
</body>
</html>
"""


def write_all(repo_root: Path, artifact_dir: Path | None = None) -> None:
    md = generate_system_notes_md(TOSR_SYSTEM)
    (repo_root / "SYSTEM_NOTES.md").write_text(md, encoding="utf-8")

    html = generate_trainer_html(TOSR_SYSTEM)
    (repo_root / "tosr-trainer.html").write_text(html, encoding="utf-8")
    if artifact_dir is not None:
        artifact_dir.mkdir(parents=True, exist_ok=True)
        (artifact_dir / "tosr-trainer.html").write_text(html, encoding="utf-8")


if __name__ == "__main__":
    write_all(Path(__file__).resolve().parent.parent)
    print("Generated SYSTEM_NOTES.md and tosr-trainer.html")
