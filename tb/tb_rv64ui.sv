`timescale 1ns/1ps
`include "cpu_defs.svh"

module tb_rv64ui;

logic            clk;
logic            rst;
logic [XLEN-1:0] pc_debug;
logic [XLEN-1:0] result_debug;
logic [63:0]     tohost_addr;
int              cycles;

top dut (
    .clk         (clk),
    .rst         (rst),
    .pc_debug    (pc_debug),
    .result_debug(result_debug)
);

initial clk = 1'b0;
always #5 clk = ~clk;

initial begin
    if (!$value$plusargs("TOHOST=%h", tohost_addr))
        tohost_addr = 64'h8000;

    rst = 1'b1;
    cycles = 0;
    repeat (2) @(posedge clk);
    #1;
    rst = 1'b0;

    forever begin
        @(posedge clk);
        cycles++;
        if (dut.d_we && (dut.d_addr == tohost_addr)) begin
            logic [63:0] tohost_val;
            tohost_val = dut.rdata2;
            if (tohost_val == 64'd1) begin
                $display("PASS (cycles=%0d)", cycles);
                $finish;
            end else if (tohost_val != 64'd0) begin
                $display("FAIL: tohost=0x%0h (testnum=%0d, pc=0x%0h)",
                         tohost_val, tohost_val >> 1, dut.pc);
                $fatal(1, "rv64ui fail");
            end
        end
        if (cycles >= 50000) begin
            $display("TIMEOUT: pc=0x%0h gp=0x%0h", dut.pc, dut.topreg.regs[3]);
            $fatal(1, "rv64ui timeout");
        end
    end
end

endmodule
