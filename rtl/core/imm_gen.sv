`include "cpu_defs.svh"
module imm_gen (
    input  logic [31:0] instr,
    output logic [XLEN-1:0] imm_ext
);

always_comb begin
    case (instr[6:0])
        7'b0100011:               imm_ext = {{(XLEN-12){instr[31]}}, instr[31:25], instr[11:7]};                             // S-type (SB, SH, SW, SD)
        7'b1100011:               imm_ext = {{(XLEN-13){instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}; // B-type (BEQ, BNE, BLT, BGE, BLTU, BGEU)
        7'b1101111:               imm_ext = {{(XLEN-21){instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0}; // J-type (JAL)
        7'b0110111, 7'b0010111:   imm_ext = XLEN'($signed({instr[31:12], 12'b0}));                                          // U-type (LUI, AUIPC)
        default:                  imm_ext = {{(XLEN-12){instr[31]}}, instr[31:20]};                                          // I-type (OP-IMM, OP-IMM-32, Load, JALR)
    endcase
end

endmodule
