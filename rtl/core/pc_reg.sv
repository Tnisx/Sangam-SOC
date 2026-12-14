`include "cpu_defs.svh"
module pc_reg (
    input  logic        clk,
    input  logic        rst,
    input  logic [XLEN-1:0] pc_next,
    output logic [XLEN-1:0] pc
);

always_ff @(posedge clk) begin
    if (rst)
        pc <= XLEN'(0);
    else
        pc <= pc_next;
end

endmodule
