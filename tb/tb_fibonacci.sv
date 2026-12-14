`timescale 1ns/1ps
`include "cpu_defs.svh"

module tb_fibonacci;

logic clk;
logic rst;
logic [XLEN-1:0] pc_debug;
logic [XLEN-1:0] result_debug;

top #(.HEX_FILE("programs/fibonacci.hex")) dut (
    .clk         (clk),
    .rst         (rst),
    .pc_debug    (pc_debug),
    .result_debug(result_debug)
);

always #5 clk = ~clk;

initial begin
    $dumpfile("sim/fibonacci.vcd");
    $dumpvars(0, tb_fibonacci);

    clk = 1'b0;
    rst = 1'b1;
    #50;
    rst = 1'b0;

    #900;

    $display("Fibonacci Sequence:");
    for (int i = 0; i < 10; i = i + 1) begin
        logic [31:0] word;
        word = i[0] ? dut.topum.ram[i/2][63:32] : dut.topum.ram[i/2][31:0];
        $display("FS[%0d] = %0d", i, word);
    end
    $finish;
end

endmodule
