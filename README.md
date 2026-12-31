# The Art of Verification: Verification Basics demos

The code for every lesson of the free [Verification Basics course](https://theartofverification.com/verification-basics-course/) on [theartofverification.com](https://theartofverification.com/).

Each lesson takes one small design, plants bugs in it, and shows a bench finding them. Every file here is the exact file from the lesson, and every expected output comes from a real run on Synopsys VCS X-2025.06-SP1 on EDA Playground. The run date is in each file's header.

## Lessons

| # | Lesson | Folder | Top module |
|---|---|---|---|
| 1 | [How to Think Like a Verification Engineer: From Spec to Scenarios](https://theartofverification.com/how-to-think-like-a-verification-engineer/) | [`01-think-like-a-verifier`](01-think-like-a-verifier/) | `alu_tb` |
| 2 | [The Thought Process Behind Great Verification: 5 Habits That Find Real Bugs](https://theartofverification.com/verification-thinking-habits/) | [`02-thinking-habits`](02-thinking-habits/) | `tav_top` |
| 3 | [How to Build a Strong Verification Plan: From Spec to Sign-Off](https://theartofverification.com/verification-plan/) | [`03-verification-plan`](03-verification-plan/) | `tav_top` |
| 4 | [The Stages of IP Verification: From Plan to Sign-Off (With a UVM Example)](https://theartofverification.com/ip-verification-stages/) | [`04-ip-verification-stages`](04-ip-verification-stages/) | `tav_top` |
| 5 | [Stress Verification in UVM: Finding the Bugs Normal Random Testing Misses](https://theartofverification.com/stress-verification/) | [`05-stress-verification`](05-stress-verification/) | `tav_top` |
| 6 | [Debugging in Verification: The Art and Science of Finding the Real Bug](https://theartofverification.com/debugging-in-verification/) | [`06-debugging`](06-debugging/) | `tav_top` |
| 7 | [How to Solve a Complex Verification Issue: Reproduce, Shrink and Isolate a Rare Bug](https://theartofverification.com/intermittent-bug-debugging/) | [`07-rare-bug-debugging`](07-rare-bug-debugging/) | `tav_top` |
| 8 | [Formal vs Functional Verification: What Each One Proves, With a Real Example](https://theartofverification.com/formal-vs-functional-verification/) | [`08-formal-vs-functional`](08-formal-vs-functional/) | `tav_top` |

## Bonus

| Post | Folder |
|---|---|
| [Where to Use Formal Verification: A Fit Test on Three Real Blocks](https://theartofverification.com/where-to-use-formal-verification/) | [`bonus-where-to-use-formal`](bonus-where-to-use-formal/) |
| [Clock Multiplication vs Division: How Each Works and How to Verify It](https://theartofverification.com/clock-multiplication-vs-division/) | [`bonus-clock-multiplication-vs-division`](bonus-clock-multiplication-vs-division/) |
| [RISC-V Verification: Check Every Instruction Against an ISS Golden Model](https://theartofverification.com/risc-v-verification/) | [`bonus-risc-v-verification`](bonus-risc-v-verification/) |
| [SoC Verification: The Key Areas, and How to Check the Glue Between IPs](https://theartofverification.com/soc-verification/) | [`bonus-soc-verification`](bonus-soc-verification/) |
| [UVM RAL: A Complete Guide With a Working APB Example](https://theartofverification.com/uvm-ral/) | [`bonus-uvm-ral`](bonus-uvm-ral/) |
| [UVM Virtual Sequence and Virtual Sequencer: A Complete Guide With a Working Example](https://theartofverification.com/uvm-virtual-sequence/) | [`bonus-uvm-virtual-sequence`](bonus-uvm-virtual-sequence/) |
| [Virtual Interface in UVM: Pass It with uvm_config_db, Tested on VCS](https://theartofverification.com/uvm-virtual-interface/) | [`bonus-uvm-virtual-interface`](bonus-uvm-virtual-interface/) |
| [Reset Testing in UVM: phase.jump() With a Working Example](https://theartofverification.com/uvm-reset-phase-jump/) | [`bonus-uvm-reset-phase-jump`](bonus-uvm-reset-phase-jump/) |
| [SystemVerilog Streaming Operator: Pack, Unpack and Byte Swap](https://theartofverification.com/systemverilog-streaming-operator/) | [`bonus-systemverilog-streaming-operator`](bonus-systemverilog-streaming-operator/) |
| [Inheritance in SystemVerilog: extends, super and virtual](https://theartofverification.com/systemverilog-inheritance/) | [`bonus-systemverilog-inheritance`](bonus-systemverilog-inheritance/) |
| [create() vs new() in UVM: What Changes](https://theartofverification.com/uvm-create-vs-new/) | [`bonus-uvm-create-vs-new`](bonus-uvm-create-vs-new/) |
| [SystemVerilog Mailbox: put, get, Bounded and Parameterized](https://theartofverification.com/systemverilog-mailbox/) | [`bonus-systemverilog-mailbox`](bonus-systemverilog-mailbox/) |
| [The this Keyword in SystemVerilog: When and Why](https://theartofverification.com/systemverilog-this-keyword/) | [`bonus-systemverilog-this-keyword`](bonus-systemverilog-this-keyword/) |
| [Polymorphism in SystemVerilog: One Handle, Many Classes](https://theartofverification.com/systemverilog-polymorphism/) | [`bonus-systemverilog-polymorphism`](bonus-systemverilog-polymorphism/) |
| [Encapsulation in SystemVerilog: local, protected and public](https://theartofverification.com/systemverilog-encapsulation/) | [`bonus-systemverilog-encapsulation`](bonus-systemverilog-encapsulation/) |
| [randcase vs randsequence in SystemVerilog, With Examples](https://theartofverification.com/systemverilog-randcase-randsequence/) | [`bonus-systemverilog-randcase-randsequence`](bonus-systemverilog-randcase-randsequence/) |
| [ifdef vs plusargs in SystemVerilog: Compile Time vs Run Time](https://theartofverification.com/systemverilog-ifdef-vs-plusargs/) | [`bonus-systemverilog-ifdef-vs-plusargs`](bonus-systemverilog-ifdef-vs-plusargs/) |
| [Unique Values in SystemVerilog Without randomize()](https://theartofverification.com/systemverilog-unique-values-without-randomize/) | [`bonus-systemverilog-unique-values`](bonus-systemverilog-unique-values/) |
| [rand_mode vs constraint_mode in SystemVerilog](https://theartofverification.com/systemverilog-rand-mode-constraint-mode/) | [`bonus-systemverilog-rand-mode-constraint-mode`](bonus-systemverilog-rand-mode-constraint-mode/) |
| [SystemVerilog Assertions: What They Are and Why They Pay Off](https://theartofverification.com/systemverilog-assertions-advantages/) | [`bonus-systemverilog-assertions`](bonus-systemverilog-assertions/) |
| [UVM vs SystemVerilog: The Real Advantages, Shown in Code](https://theartofverification.com/uvm-vs-systemverilog-advantages/) | [`bonus-uvm-vs-systemverilog`](bonus-uvm-vs-systemverilog/) |
| [uvm_report_catcher: Demote a UVM_ERROR to a Warning](https://theartofverification.com/uvm-report-catcher-error-demoter/) | [`bonus-uvm-report-catcher`](bonus-uvm-report-catcher/) |
| [UVM Callbacks vs Factory: When to Use Each](https://theartofverification.com/uvm-callbacks-vs-factory/) | [`bonus-uvm-callbacks-vs-factory`](bonus-uvm-callbacks-vs-factory/) |
| [How UVM Callbacks Work: Hooks, Order and exit_on](https://theartofverification.com/how-uvm-callbacks-work/) | [`bonus-how-uvm-callbacks-work`](bonus-how-uvm-callbacks-work/) |
| [SystemVerilog Assertion Examples with Timing Diagrams](https://theartofverification.com/systemverilog-assertion-operators-examples/) | [`bonus-sva-operators-examples`](bonus-sva-operators-examples/) |
| [SVA Examples Part 2: $stable, $past, disable iff and Repetition](https://theartofverification.com/sva-stable-past-repetition-examples/) | [`bonus-sva-part-2-examples`](bonus-sva-part-2-examples/) |
| [Build a UVM Environment, Part 1: Design, Interface, Transaction and Driver](https://theartofverification.com/build-uvm-environment-part-1/) | [`bonus-uvm-environment`](bonus-uvm-environment/) |
| [CDC Verification in 2027: Synchronizers, RDC, SVA and UVM Guide](https://theartofverification.com/clock-domain-crossing-cdc-verification/) | [`bonus-cdc-verification`](bonus-cdc-verification/) |

## How to run any demo

1. Open [EDA Playground](https://www.edaplayground.com/) and sign in (free).
2. Paste the lesson's `.sv` file into testbench.sv. Leave design.sv empty.
3. Pick Synopsys VCS. For lessons 2 to 8, also pick UVM 1.2.
4. Set the top module from the table above and run.
5. Add `+BUG=1`, `+BUG=2` or `+BUG=3` to Run Options to switch one planted bug on, and watch the bench catch it.

Lesson 8 also has a formal harness that runs on free, open-source Yosys. Its README has the commands.

## Naming

From lesson 2 on, every name the bench defines starts with `tav_`, so you can tell the demo code apart from UVM library code at a glance.

## Questions or a bug in a demo?

Open an issue here, or comment on the lesson.

## License

MIT. See `LICENSE`. Use the demos freely; please keep the header that credits The Art of Verification.
