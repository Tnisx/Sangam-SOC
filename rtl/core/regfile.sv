`include "cpu_defs.svh"

module regfile (
    input  logic        clk,
    input  logic        rst,
    input  logic        we,
    input  logic [4:0]  rs1,
    input  logic [4:0]  rs2,
    input  logic [4:0]  rd,
    input  logic [XLEN-1:0] ddata,
    output logic [XLEN-1:0] rdata1,
    output logic [XLEN-1:0] rdata2
);

logic [XLEN-1:0] regs[32];

assign rdata1 = (rs1 == 5'd0) ? '0 : 
                (we &&(rd !=0)&&(rd==rs1))?ddata:regs[rs1];
assign rdata2 = (rs2 == 5'd0) ? '0 : 
                (we &&(rd !=0)&&(rd==rs2))?ddata:regs[rs2];

always_ff @(posedge clk) begin: regwrite
 if (we && (rd != 5'd0))
        regs[rd] <= ddata;

end

endmodule
