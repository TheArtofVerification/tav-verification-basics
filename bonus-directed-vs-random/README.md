# Bonus: Directed Testing vs Constrained Random Verification

Post: https://theartofverification.com/directed-vs-constrained-random/

One small design (`tav_sat_add`, an 8-bit adder that wraps or saturates), tested three ways on Synopsys VCS (EDA Playground):

1. **directed**: 5 hand-written vectors
2. **random**: 1000 unconstrained random vectors
3. **both**: the same 1000 random vectors, then one directed vector for every empty coverage bin

## Run it

Paste `tav_dvr.sv` into testbench.sv on EDA Playground, leave design.sv empty, pick Synopsys VCS and set the top module to `tav_top`. Put the options in Run options.

| Option | Meaning |
|---|---|
| `+TEST=directed` / `random` / `both` | which way to test (default: both) |
| `+N=<items>` | number of random vectors (default: 1000) |
| `+BUG=1` | overflow flag wrong when the sum is exactly 256 |
| `+BUG=2` | saturate mode gets 255 + 255 wrong |

## Results on VCS (default seed)

| Run | no bug | +BUG=1 | +BUG=2 |
|---|---|---|---|
| directed | PASS, 7 of 12 bins empty (69.44%) | PASS (missed) | PASS (missed) |
| random | PASS, 4 of 12 bins empty (77.78%) | FAIL, first mismatch at item 366, 5 mismatches | PASS (missed) |
| both | PASS, 1004 vectors, 100.00% | FAIL, 5 mismatches | FAIL, gap closer a=255 b=255 sat=1 got 254 |

Full logs: `expected_output.txt`.
