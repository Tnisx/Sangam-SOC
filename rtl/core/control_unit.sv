`include "cpu_defs.svh"

module control_unit (
    input  logic [6:0]  opcode,
    input  logic [2:0]  funct3,
    input  logic        funct7_6,
    input  logic [11:0] funct12,
    output ctrl_t       ctrl
);

always_comb begin
    ctrl.we           = 1'b0;
    ctrl.alu_op       = ALU_ADD;
    ctrl.alu_src      = 1'b0;
    ctrl.mem_write    = 1'b0;
    ctrl.mem_to_reg   = 1'b0;
    ctrl.branch       = 1'b0;
    ctrl.jal          = 1'b0;
    ctrl.jalr         = 1'b0;
    ctrl.lui          = 1'b0;
    ctrl.auipc        = 1'b0;
    ctrl.lsmem        = 2'b00;
    ctrl.lsmem_signed = 1'b0;
    ctrl.csr_en       = 1'b0;
    ctrl.ecall        = 1'b0;
    ctrl.mret         = 1'b0;
    ctrl.ebreak       = 1'b0;

    case (opcode)
        // R-type ALU instructions (ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND)
        7'b0110011: begin
            ctrl.we = 1'b1;
            case (funct3)
                3'b000: ctrl.alu_op = funct7_6 ? ALU_SUB : ALU_ADD; // SUB / ADD
                3'b001: ctrl.alu_op = ALU_SLL;                      // SLL
                3'b010: ctrl.alu_op = ALU_SLT;                      // SLT
                3'b011: ctrl.alu_op = ALU_SLTU;                     // SLTU
                3'b100: ctrl.alu_op = ALU_XOR;                      // XOR
                3'b101: ctrl.alu_op = funct7_6 ? ALU_SRA : ALU_SRL; // SRA / SRL
                3'b110: ctrl.alu_op = ALU_OR;                       // OR
                3'b111: ctrl.alu_op = ALU_AND;                      // AND
            endcase
        end

        // I-type ALU instructions (ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI)
        7'b0010011: begin
            ctrl.we      = 1'b1;
            ctrl.alu_src = 1'b1;
            case (funct3)
                3'b000: ctrl.alu_op = ALU_ADD;                      // ADDI
                3'b010: ctrl.alu_op = ALU_SLT;                      // SLTI
                3'b011: ctrl.alu_op = ALU_SLTU;                     // SLTIU
                3'b100: ctrl.alu_op = ALU_XOR;                      // XORI
                3'b110: ctrl.alu_op = ALU_OR;                       // ORI
                3'b111: ctrl.alu_op = ALU_AND;                      // ANDI
                3'b001: ctrl.alu_op = ALU_SLL;                      // SLLI
                3'b101: ctrl.alu_op = funct7_6 ? ALU_SRA : ALU_SRL; // SRAI / SRLI
            endcase
        end

        // Load instructions (LB, LH, LW, LBU, LHU,LD, LWU)
        7'b0000011: begin
            ctrl.we         = 1'b1;
            ctrl.alu_src    = 1'b1;
            ctrl.mem_to_reg = 1'b1;
            ctrl.alu_op     = ALU_ADD;
            case (funct3)
                3'b000: begin ctrl.lsmem = 2'b00; ctrl.lsmem_signed = 1'b1; end // LB
                3'b001: begin ctrl.lsmem = 2'b01; ctrl.lsmem_signed = 1'b1; end // LH
                3'b010: begin ctrl.lsmem = 2'b10; ctrl.lsmem_signed = 1'b1; end // LW
                3'b011: begin ctrl.lsmem = 2'b11; ctrl.lsmem_signed = 1'b1; end // LD
                3'b100: begin ctrl.lsmem = 2'b00; ctrl.lsmem_signed = 1'b0; end // LBU
                3'b101: begin ctrl.lsmem = 2'b01; ctrl.lsmem_signed = 1'b0; end // LHU
                3'b110: begin ctrl.lsmem = 2'b10; ctrl.lsmem_signed = 1'b0; end // LWU
                default: ;
            endcase
        end

        // Store instructions (SB, SH, SW, SD)
        7'b0100011: begin
            ctrl.alu_src   = 1'b1;
            ctrl.mem_write = 1'b1;
            ctrl.alu_op    = ALU_ADD;
            case (funct3)
                3'b000: ctrl.lsmem = 2'b00; // SB
                3'b001: ctrl.lsmem = 2'b01; // SH
                3'b010: ctrl.lsmem = 2'b10; // SW
                3'b011: ctrl.lsmem = 2'b11; // SD
                default: ;
            endcase
        end

        // Branch instructions (BEQ, BNE, BLT, BGE, BLTU, BGEU)
        7'b1100011: begin
            ctrl.branch = 1'b1;
            case (funct3)
                3'b000: ctrl.alu_op = ALU_SUB;  // BEQ
                3'b001: ctrl.alu_op = ALU_SUB;  // BNE
                3'b100: ctrl.alu_op = ALU_SLT;  // BLT
                3'b101: ctrl.alu_op = ALU_SLT;  // BGE
                3'b110: ctrl.alu_op = ALU_SLTU; // BLTU
                3'b111: ctrl.alu_op = ALU_SLTU; // BGEU
                default: ;
            endcase
        end

        // JAL (Jump and Link)
        7'b1101111: begin
            ctrl.jal = 1'b1;
            ctrl.we  = 1'b1;
        end

        // JALR (Jump and Link Register)
        7'b1100111: begin
            ctrl.jalr    = 1'b1;
            ctrl.we      = 1'b1;
            ctrl.alu_src = 1'b1;
            ctrl.alu_op  = ALU_ADD;
        end

        // LUI (Load Upper Immediate)
        7'b0110111: begin
            ctrl.we  = 1'b1;
            ctrl.lui = 1'b1;
        end

        // AUIPC (Add Upper Immediate to PC)
        7'b0010111: begin
            ctrl.we    = 1'b1;
            ctrl.auipc = 1'b1;
        end

        // SYSTEM / Zicsr instructions (ECALL, MRET, EBREAK, CSRRW/S/C/I)
        7'b1110011: begin
            if (funct3 == 3'b000) begin
                case (funct12)
                    12'h000: ctrl.ecall  = 1'b1; // ECALL
                    12'h302: ctrl.mret   = 1'b1; // MRET
                    12'h001: ctrl.ebreak = 1'b1; // EBREAK
                    default: ;
                endcase
            end else begin
                ctrl.csr_en = 1'b1;              // CSRRW, CSRRS, CSRRC, CSRRWI, CSRRSI, CSRRCI
                ctrl.we     = 1'b1;
            end
        end

        default: ;
    endcase
end

endmodule
