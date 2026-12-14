`include "cpu_defs.svh"

module top #(
    parameter string HEX_FILE = "programs/print.hex"
) (
    input  logic        clk,
    input  logic        rst,
    output logic [XLEN-1:0] pc_debug,
    output logic [XLEN-1:0] result_debug
);
// Logic Declaration
logic        zero;
logic [XLEN-1:0] result;
logic [XLEN-1:0] rdata1, rdata2, imm_ext;
logic [XLEN-1:0] mem_rdata;
ctrl_t       ctrl;

logic [XLEN-1:0] pc, pc_next, pc_4;
logic        branch_taken;
logic [XLEN-1:0] auipc_val;
logic [XLEN-1:0] csr_rdata;
logic [XLEN-1:0] mtvec;
logic [XLEN-1:0] mepc;
logic [31:0] instr;
logic        branch_cond;
logic        d_we;
logic [XLEN-1:0]   d_addr;
logic [XLEN-1:0]   d_wdata;
logic [(XLEN/8)-1:0] d_wstrb;
logic [XLEN-1:0]   d_rdata;


assign pc_4      = pc + XLEN'(4);
assign auipc_val = pc + imm_ext;

imm_gen topgen (
    .instr  (instr),
    .imm_ext(imm_ext)
);

control_unit topcu (
    .opcode  (instr[6:0]),
    .funct3  (instr[14:12]),
    .funct7_6(instr[30]),
    .funct12 (instr[31:20]),
    .ctrl    (ctrl)
);

regfile topreg (
    .clk   (clk),
    .rst   (rst),
    .we    (ctrl.we),
    .rs1   (instr[19:15]),
    .rs2   (instr[24:20]),
    .rd    (instr[11:7]),
    .ddata (ctrl.csr_en     ? csr_rdata :
            (ctrl.jal || ctrl.jalr) ? pc_4 :
            ctrl.lui        ? imm_ext :
            ctrl.auipc      ? auipc_val :
            ctrl.mem_to_reg ? mem_rdata : result),
    .rdata1(rdata1),
    .rdata2(rdata2)
);

alu topalu (
    .a      (rdata1),
    .b      (ctrl.alu_src ? imm_ext : rdata2),
    .op     (ctrl.alu_op),
    .word_op(ctrl.word_op),
    .result (result),
    .zero   (zero)
);

pc_reg toppc (
    .clk    (clk),
    .rst    (rst),
    .pc_next(pc_next),
    .pc     (pc)
);

branch_man topbranch (
    .in         (instr[14:12]),
    .zero       (zero),
    .result     (result[0]),
    .branch_cond(branch_cond)
);

csr topcsr (
    .clk      (clk),
    .rst      (rst),
    .csr_addr (instr[31:20]),
    .funct3_lo(instr[13:12]),
    .csr_en   (ctrl.csr_en),
    .ecall    (ctrl.ecall),
    .mret     (ctrl.mret),
    .ebreak   (ctrl.ebreak),
    .pc       (pc),
    .csr_wdata(instr[14] == 1'b0 ? rdata1 : XLEN'(instr[19:15])),
    .rs1_x0   (instr[19:15] == 5'd0),
    .csr_rdata(csr_rdata),
    .mtvec    (mtvec),
    .mepc     (mepc)
);

lsu toplsu(
    .mem_write(ctrl.mem_write),
    .mem_to_reg(ctrl.mem_to_reg),
    .lsmem(ctrl.lsmem),
    .lsmem_signed(ctrl.lsmem_signed),
    .addr(result),
    .wdata(rdata2),
    .rdata(mem_rdata),
    .d_we(d_we),
    .d_addr(d_addr),
    .d_wdata(d_wdata),
    .d_wstrb(d_wstrb),
    .d_rdata(d_rdata)
);
unified_mem #(.HEX_FILE(HEX_FILE)) topum (
    .clk     (clk),
    .if_addr (pc),
    .if_rdata(instr),
	.d_we    (d_we),
    .d_addr  (d_addr),
	.d_wdata (d_wdata),
  	.d_wstrb (d_wstrb),
	.d_rdata (d_rdata)
    );
assign branch_taken = ctrl.branch & branch_cond;

always_comb begin
    if (ctrl.jal)
        pc_next = pc + imm_ext;
    else if (ctrl.jalr)
        pc_next = {result[XLEN-1:1], 1'b0};
    else if (branch_taken)
        pc_next = pc + imm_ext;
    else if (ctrl.ecall | ctrl.ebreak)
        pc_next = mtvec;
    else if (ctrl.mret)
        pc_next = mepc;
    else
        pc_next = pc_4;
end

assign pc_debug     = pc;
assign result_debug = result;

endmodule
