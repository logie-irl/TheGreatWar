# Engine simulator (Python)

A Python mirror of `GameCore`'s rules and AI, so balance and AI changes can be tested without a Mac.
It must be kept in sync with the Swift engine by hand.

```sh
python3 sim.py 300   # 300 games, Phase-1 greedy AI vs itself
python3 exp2.py      # new planning AI (ai2.py) vs itself and vs the greedy AI
```

Results on 2026-11-29 (Ridge 104, 120 games per row):

| Matchup | Germans | British | Median turns |
|---|---|---|---|
| Greedy vs greedy (300 games) | 69% | 31% | 36 |
| Planning vs planning | 54% | 46% | 37 |
| Planning (British) vs greedy | 46% | 54% | 35 |
| Greedy (British) vs planning | 78% | 22% | 36 |
