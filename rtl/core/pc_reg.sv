`include "cpu_defs.svh"
module pc_reg (
    input  logic        en,
    input  logic        clk,
    input  logic        rst,
    input  logic [XLEN-1:0] pc_next,
    output logic [XLEN-1:0] pc
);

always_ff@(posedge clk) begin : PC
if(rst)
  pc<=XLEN'(0);
else if(en)
   pc<=pc_next;
    
end

endmodule
