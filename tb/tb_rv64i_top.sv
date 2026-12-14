`timescale 1ns/1ps
`include "cpu_defs.svh"

module tb_rv64i_top;

logic            clk, rst;
logic [XLEN-1:0] pc_debug, result_debug;

top #(.HEX_FILE("programs/rv64i_full.hex")) dut (
    .clk         (clk),
    .rst         (rst),
    .pc_debug    (pc_debug),
    .result_debug(result_debug)
);

always #5 clk = ~clk;

int pass_cnt = 0;
int fail_cnt = 0;

task automatic check_reg(input int idx, input logic [63:0] exp);
    if (dut.topreg.regs[idx] === exp) begin
        pass_cnt++;
    end else begin
        $display("FAIL x%0d: got 0x%016h, expected 0x%016h", idx, dut.topreg.regs[idx], exp);
        fail_cnt++;
    end
endtask

initial begin
    clk = 1'b0;
    rst = 1'b1;
    #22;
    rst = 1'b0;

    // 19 instructions -> 25 cycles is plenty to reach `done`
    repeat (25) @(posedge clk);
    #1;

    check_reg(1,  64'hFFFF_FFFF_8000_0000); // LUI sign-ext
    check_reg(2,  64'h0000_0002_0000_0000); // SLLI 33
    check_reg(3,  64'hFFFF_FFFF_8000_0000); // ADDIW wrap + sign-ext
    check_reg(4,  64'hFFFF_FFFF_8000_0001); // ADDW
    check_reg(5,  64'hFFFF_FFFF_FFFF_FFFF); // SUBW
    check_reg(7,  64'h0000_0002_0000_0000); // LD from 0x8000
    check_reg(8,  64'h0000_0000_8000_0000); // LWU from 0x8008
    check_reg(9,  64'hFFFF_FFFF_8000_0000); // LW from 0x8008
    check_reg(12, 64'h0000_0000_0800_0000); // SRLW
    check_reg(13, 64'hFFFF_FFFF_F800_0000); // SRAW

    $display("Full RV64I top CPU test: %0d passed, %0d failed (PC=0x%0h)", pass_cnt, fail_cnt, pc_debug);
    if (fail_cnt != 0) $fatal(1, "RV64I top test failed");
    $finish;
end

endmodule
