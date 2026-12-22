`timescale 1ns/1ps
`include "cpu_defs.svh"

module tb_hazard;

logic clk;
logic rst;
logic [XLEN-1:0] pc_debug;
logic [XLEN-1:0] result_debug;

int pass_cnt = 0;
int fail_cnt = 0;
int cycles   = 0;

top #(.HEX_FILE("programs/hazard_test.hex")) dut (
    .clk         (clk),
    .rst         (rst),
    .pc_debug    (pc_debug),
    .result_debug(result_debug)
);

always #5 clk = ~clk;

task automatic check_reg(input string name, input int idx, input logic [XLEN-1:0] exp);
    logic [XLEN-1:0] got;
    got = (idx == 0) ? '0 : dut.topreg.regs[idx];
    if (got === exp) begin
        $display("PASS %s: x%0d = 0x%0h", name, idx, got);
        pass_cnt++;
    end else begin
        $display("FAIL %s: x%0d got 0x%0h, expected 0x%0h", name, idx, got, exp);
        fail_cnt++;
    end
endtask

initial begin
    clk = 1'b0;
    rst = 1'b1;
    repeat (2) @(posedge clk);
    #1;
    rst = 1'b0;

    // run long enough for all 45 instructions plus stalls/flushes
    repeat (120) begin
        @(posedge clk);
        cycles++;
    end

    check_reg("ex_mem_fwd",        2,  64'd15);
    check_reg("mem_wb_fwd",        4,  64'd10);
    check_reg("ex_mem_priority",   6,  64'd9);
    check_reg("wb_id_bypass",      8,  64'd43);
    check_reg("x0_ignored",        9,  64'd0);
    check_reg("load_use_val",      12, 64'h55);
    check_reg("load_use_consumer", 13, 64'h56);
    check_reg("load_x0",           14, 64'd4);
    check_reg("load_to_beq",       16, 64'd77);
    check_reg("load_to_store",     18, 64'h55);
    check_reg("beq_flush_slot1",   20, 64'd0);
    check_reg("beq_flush_slot2",   21, 64'd0);
    check_reg("beq_target",        22, 64'd5);
    check_reg("jal_link",          23, 64'h8c);
    check_reg("jal_flush_slot1",   24, 64'd0);
    check_reg("jal_flush_slot2",   25, 64'd0);
    check_reg("jal_target",        26, 64'd8);
    check_reg("jalr_link",         28, 64'ha4);
    check_reg("jalr_flush_slot1",  29, 64'd0);
    check_reg("jalr_flush_slot2",  30, 64'd0);
    check_reg("jalr_target",       31, 64'd12);

    $display("done in %0d cycles: %0d passed, %0d failed", cycles, pass_cnt, fail_cnt);
    if (fail_cnt != 0)
        $fatal(1, "hazard test failed");
    $finish;
end

endmodule
