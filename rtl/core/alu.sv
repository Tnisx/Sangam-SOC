`include "cpu_defs.svh"

module alu (
    input  logic [XLEN-1:0] a,
    input  logic [XLEN-1:0] b,
    input  alu_op_t     op,
    input  logic        word_op,
    output logic [XLEN-1:0] result,
    output logic        zero
);

logic [31:0] res32;

always_comb begin
    res32 = 32'b0;
    if (XLEN == 64 && word_op) begin
        case (op)
            ALU_ADD: res32 = a[31:0] + b[31:0];
            ALU_SUB: res32 = a[31:0] - b[31:0];
            ALU_SLL: res32 = a[31:0] << b[4:0];
            ALU_SRL: res32 = a[31:0] >> b[4:0];
            ALU_SRA: res32 = $signed(a[31:0]) >>> b[4:0];
            default: res32 = 32'b0;
        endcase
        result = {{(XLEN-32){res32[31]}}, res32};
    end else begin
        case (op)
            ALU_ADD:  result = a + b;
            ALU_SUB:  result = a - b;
            ALU_OR:   result = a | b;
            ALU_AND:  result = a & b;
            ALU_XOR:  result = a ^ b;
            ALU_SLTU: result = {{(XLEN-1){1'b0}}, (a < b)};
            ALU_SLT:  result = {{(XLEN-1){1'b0}}, ($signed(a) < $signed(b))};
            ALU_SLL:  result = a << b[$clog2(XLEN)-1:0];
            ALU_SRL:  result = a >> b[$clog2(XLEN)-1:0];
            ALU_SRA:  result = $signed(a) >>> b[$clog2(XLEN)-1:0];
            default:  result = XLEN'(0);
        endcase
    end
end

assign zero = (result == XLEN'(0));

endmodule
