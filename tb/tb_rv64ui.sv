`timescale 1ns/1ps
`include "cpu_defs.svh"

module tb_rv64ui;

localparam int MEM_BYTES = 131072;
localparam int WORDS_32  = MEM_BYTES / 4;
localparam int RAM_DEPTH = MEM_BYTES / (XLEN / 8);

logic            clk;
logic            rst;
logic [XLEN-1:0] pc_debug;
logic [XLEN-1:0] result_debug;
logic [63:0]     tohost_addr;
string           hex_path;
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

    // let unified_mem's initial block finish before overwriting ram
    #0;
    if ($value$plusargs("HEX=%s", hex_path)) begin
        logic [31:0] words [0:WORDS_32-1];
        for (int j = 0; j < RAM_DEPTH; j++)
            dut.topum.ram[j] = '0;
        for (int j = 0; j < WORDS_32; j++)
            words[j] = 32'd0;
        $readmemh(hex_path, words);
        for (int j = 0; j < WORDS_32; j++) begin
            if (j[0])
                dut.topum.ram[j >> 1][63:32] = words[j];
            else
                dut.topum.ram[j >> 1][31:0]  = words[j];
        end
    end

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
            // store data comes from EX-stage forwarded rs2
            tohost_val = dut.fw_rs2;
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
