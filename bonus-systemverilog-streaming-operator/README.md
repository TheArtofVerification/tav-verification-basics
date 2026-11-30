# Bonus: SystemVerilog Streaming Operator, Pack, Unpack and Byte Swap

Read the post: https://theartofverification.com/systemverilog-streaming-operator/

One file holds a UVM test with 9 self-checking streaming examples and a packet class (`tav_pkt`) that packs itself into bytes and unpacks back with the streaming operator.

| Check | Expression | Result on VCS |
|---|---|---|
| 1a | `{>>{32'h11223344}}` | `32'h11223344` |
| 1b | `{<<{32'h11223344}}` | `32'h22CC4488` (bit reverse) |
| 2 | `{<<8{32'h11223344}}` | `32'h44332211` (byte reverse) |
| 3 | `{<<{8'b1100_0001}}` | `8'b1000_0011` |
| 4 | `{<<4{8'hAB}}` | `8'hBA` (nibble swap) |
| 5 | `{>>8{32'h11223344}}` | `32'h11223344` (no change) |
| 6 | 48-bit target `= {>>{16'hBEEF}}` | `48'hBEEF00000000` (left-aligned) |
| 7a | packet packed to bytes | `a5 c3 03 10 20 30 7e` |
| 7b | round trip into a new packet | same as the original |

## Run it

1. Open [EDA Playground](https://www.edaplayground.com/) (free account).
2. Paste `tav_stream_uvm.sv` into testbench.sv and leave design.sv empty.
3. Pick Synopsys VCS, UVM 1.2. Set the top module to `tav_top`.
4. Run once with no option, then with `+BUG=1`.

| Option | Planted mistake | Result |
|---|---|---|
| (none) | the clean bench | 9 pass, 0 fail, 0 UVM_ERROR |
| `+BUG=1` | `unpack_bytes()` reads `crc` before `payload` | 1 FAIL: rx crc=0x10, payload 20 30 7e |

## Note on other simulators

Verilator 5.020 gave `48'h0000_0000_BEEF` for check 6 (the value on the right) and does not support `with [0 +: len]`, so check 7 cannot run there.

See `expected_output.txt`. Ran on Synopsys VCS X-2025.06-SP1 (EDA Playground), 30 Nov 2026.
