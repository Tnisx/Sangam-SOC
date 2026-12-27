`include "cpu_defs.svh"

module branch_man (
    input  logic [2:0]      in,
    input  logic [XLEN-1:0] rs1,
    input  logic [XLEN-1:0] rs2,
    output logic            branch_cond
);

always_comb begin
    case (in)
        3'b000:  branch_cond = (rs1 == rs2);                    // BEQ  : equal
        3'b001:  branch_cond = (rs1 != rs2);                    // BNE  : not equal
        3'b100:  branch_cond = ($signed(rs1) < $signed(rs2));   // BLT  : less than (signed)
        3'b101:  branch_cond = ($signed(rs1) >= $signed(rs2));  // BGE  : greater or equal (signed)
        3'b110:  branch_cond = (rs1 < rs2);                     // BLTU : less than (unsigned)
        3'b111:  branch_cond = (rs1 >= rs2);                    // BGEU : greater or equal (unsigned)
        default: branch_cond = 1'b0;                            
    endcase
end

endmodule
