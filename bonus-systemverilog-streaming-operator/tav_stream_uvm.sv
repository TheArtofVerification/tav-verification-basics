// tav_stream_uvm.sv : the SystemVerilog streaming operator (pack and unpack), a complete working example (UVM 1.2)
// The Art of Verification | theartofverification.com
// Run on Synopsys VCS X-2025.06-SP1 with UVM 1.2 (EDA Playground), 30 Nov 2026.
// EDA Playground: Synopsys VCS, UVM 1.2, top module "tav_top".
// Paste this whole file into testbench.sv and leave design.sv empty.
//
// What is in here:
//   tav_pkt           a UVM transaction (addr, len, payload[], crc) with pack_bytes() and unpack_bytes()
//                     written with the streaming operator, the way a driver and monitor serialize traffic
//   tav_stream_test   seven checks, each printed with `uvm_info and checked with `uvm_error:
//                     1 >> vs <<      2 byte reverse      3 bit reverse      4 nibble swap
//                     5 slice size on >>      6 pack into a wider target      7 packet round trip
//
// Run options:
//   (none)   all checks pass, 0 errors
//   +BUG=1   unpack_bytes() reads crc before payload (wrong field order), so the round trip fails

`include "uvm_macros.svh"

package tav_stream_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // ---------------------------------------------------------------
  // A packet that turns itself into bytes and back
  // ---------------------------------------------------------------
  class tav_pkt extends uvm_sequence_item;
    `uvm_object_utils(tav_pkt)

    bit [15:0] addr;
    bit [7:0]  len;
    bit [7:0]  payload[];
    bit [7:0]  crc;
    int        tav_bug;

    function new(string name = "tav_pkt");
      super.new(name);
    endfunction

    // Pack: fields go out left to right, 8 bits at a time.
    // The target is a dynamic array, so it is sized to fit: 2 + 1 + len + 1 bytes.
    function void pack_bytes(output bit [7:0] bytes[]);
      bytes = {>>8{addr, len, payload, crc}};
    endfunction

    // Unpack: the same order. "with [0 +: len]" tells the stream how many
    // payload bytes to take, using len, which is unpacked just before it.
    function void unpack_bytes(input bit [7:0] bytes[]);
      if (tav_bug == 1)
        {>>8{addr, len, crc, payload with [0 +: len]}} = bytes;   // BUG: crc read before payload
      else
        {>>8{addr, len, payload with [0 +: len], crc}} = bytes;
    endfunction

    function bit tav_same(tav_pkt rhs);
      if (addr != rhs.addr || len != rhs.len || crc != rhs.crc) return 0;
      if (payload.size() != rhs.payload.size()) return 0;
      foreach (payload[i]) if (payload[i] != rhs.payload[i]) return 0;
      return 1;
    endfunction

    function string convert2string();
      string s = $sformatf("addr=0x%04h len=%0d payload=", addr, len);
      foreach (payload[i]) s = {s, $sformatf("%02h ", payload[i])};
      return {s, $sformatf("crc=0x%02h", crc)};
    endfunction
  endclass

  // ---------------------------------------------------------------
  // The test: seven small checks
  // ---------------------------------------------------------------
  class tav_stream_test extends uvm_test;
    `uvm_component_utils(tav_stream_test)

    int tav_pass, tav_fail, tav_bug;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      void'($value$plusargs("BUG=%d", tav_bug));
    endfunction

    function void tav_check(string what, logic [63:0] got, logic [63:0] exp);
      if (got === exp) begin
        tav_pass++;
        `uvm_info("TAV_STREAM", $sformatf("PASS %s: got 0x%0h", what, got), UVM_LOW)
      end
      else begin
        tav_fail++;
        `uvm_error("TAV_STREAM", $sformatf("FAIL %s: got 0x%0h, expected 0x%0h", what, got, exp))
      end
    endfunction

    task run_phase(uvm_phase phase);
      bit [31:0] word = 32'h1122_3344;
      bit [31:0] r32;
      bit [7:0]  b8   = 8'b1100_0001;
      bit [7:0]  r8;
      bit [47:0] wide;
      phase.raise_objection(this);

      // 1. >> keeps the order, << reverses it (slice size 1 bit by default)
      r32 = {>>{word}};
      tav_check("1a {>>{32'h11223344}}", r32, 32'h1122_3344);
      r32 = {<<{word}};
      tav_check("1b {<<{32'h11223344}} (bit reverse)", r32, 32'h22CC_4488);

      // 2. << with a slice size of 8 reverses the bytes: endian swap
      r32 = {<<8{word}};
      tav_check("2  {<<8{32'h11223344}} (byte reverse)", r32, 32'h4433_2211);

      // 3. Bit reverse of one byte
      r8 = {<<{b8}};
      tav_check("3  {<<{8'b1100_0001}} (bit reverse)", r8, 8'b1000_0011);

      // 4. Nibble swap: slice size 4
      r8 = {<<4{8'hAB}};
      tav_check("4  {<<4{8'hAB}} (nibble swap)", r8, 8'hBA);

      // 5. A slice size on >> changes nothing: slices still go left to right
      r32 = {>>8{word}};
      tav_check("5  {>>8{32'h11223344}}", r32, 32'h1122_3344);

      // 6. Packing into a wider target: the stream is left-aligned, zeros fill the right
      wide = {>>{16'hBEEF}};
      tav_check("6  48-bit target = {>>{16'hBEEF}}", wide, 48'hBEEF_0000_0000);

      // 7. Packet round trip: pack to bytes, unpack into a new packet, compare
      begin
        tav_pkt   tx = tav_pkt::type_id::create("tx");
        tav_pkt   rx = tav_pkt::type_id::create("rx");
        bit [7:0] bytes[];
        string    s;
        tx.addr    = 16'hA5C3;
        tx.len     = 3;
        tx.payload = '{8'h10, 8'h20, 8'h30};
        tx.crc     = 8'h7E;
        tx.pack_bytes(bytes);
        foreach (bytes[i]) s = {s, $sformatf("%02h ", bytes[i])};
        `uvm_info("TAV_STREAM", $sformatf("7  tx %s", tx.convert2string()), UVM_LOW)
        `uvm_info("TAV_STREAM", $sformatf("7  packed %0d bytes: %s", bytes.size(), s), UVM_LOW)
        tav_check("7a packed byte count", bytes.size(), 7);
        rx.tav_bug = tav_bug;
        rx.unpack_bytes(bytes);
        `uvm_info("TAV_STREAM", $sformatf("7  rx %s", rx.convert2string()), UVM_LOW)
        tav_check("7b round trip (1 = same)", rx.tav_same(tx), 1);
      end

      `uvm_info("TAV_STREAM", $sformatf("Checks: %0d pass, %0d fail", tav_pass, tav_fail), UVM_NONE)
      phase.drop_objection(this);
    endtask
  endclass

endpackage

module tav_top;
  import uvm_pkg::*;
  import tav_stream_pkg::*;
  initial run_test("tav_stream_test");
endmodule
