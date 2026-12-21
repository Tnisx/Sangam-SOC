`timescale 1ns/1ps
`include "cpu_defs.svh"

module tb_rv64i;

logic            clk, rst;
logic [31:0]     instr;
logic [XLEN-1:0] pc, a, b, imm_ext, alu_res;
logic            zero, branch_cond;
ctrl_t           ctrl;

// LSU signals
logic [XLEN-1:0] lsu_wdata, lsu_rdata, d_addr, d_wdata, d_rdata;
logic [7:0]      d_wstrb;
logic            d_we;

// CSR signals
logic [XLEN-1:0] csr_wdata, csr_rdata, mtvec, mepc;

int pass_cnt = 0;
int fail_cnt = 0;

always #5 clk = ~clk;

control_unit u_cu (
    .opcode  (instr[6:0]),
    .funct3  (instr[14:12]),
    .funct7_6(instr[30]),
    .funct12 (instr[31:20]),
    .ctrl    (ctrl)
);

imm_gen u_imm (
    .instr  (instr),
    .imm_ext(imm_ext)
);

alu u_alu (
    .a      (a),
    .b      (ctrl.alu_src ? imm_ext : b),
    .op     (ctrl.alu_op),
    .word_op(ctrl.word_op),
    .result (alu_res),
    .zero   (zero)
);

branch_man u_branch (
    .in         (instr[14:12]),
    .zero       (zero),
    .result     (alu_res[0]),
    .branch_cond(branch_cond)
);

lsu u_lsu (
    .ex_mem_write    (ctrl.mem_write),
    .ex_lsmem        (ctrl.lsmem),
    .ex_addr         (alu_res),
    .ex_wdata        (lsu_wdata),
    .ex_byte_off     (),
    .d_we            (d_we),
    .d_addr          (d_addr),
    .d_wdata         (d_wdata),
    .d_wstrb         (d_wstrb),
    .mem_to_reg      (ctrl.mem_to_reg),
    .mem_lsmem       (ctrl.lsmem),
    .mem_lsmem_signed(ctrl.lsmem_signed),
    .mem_byte_off    (alu_res[2:0]),
    .d_rdata         (d_rdata),
    .rdata           (lsu_rdata)
);

csr u_csr (
    .clk      (clk),
    .rst      (rst),
    .csr_addr (instr[31:20]),
    .funct3_lo(instr[13:12]),
    .csr_en   (ctrl.csr_en),
    .ecall    (ctrl.ecall),
    .mret     (ctrl.mret),
    .ebreak   (ctrl.ebreak),
    .pc       (pc),
    .csr_wdata(csr_wdata),
    .rs1_x0   (instr[19:15] == 5'd0),
    .csr_rdata(csr_rdata),
    .mtvec    (mtvec),
    .mepc     (mepc)
);

task automatic check64(input string name, input logic [63:0] got, input logic [63:0] exp);
    if (got === exp) begin
        pass_cnt++;
    end else begin
        $display("FAIL [%s]: got 0x%016h, expected 0x%016h", name, got, exp);
        fail_cnt++;
    end
endtask

initial begin
    clk       = 1'b0;
    rst       = 1'b1;
    instr     = 32'd0;
    pc        = 64'd0;
    a         = 64'd0;
    b         = 64'd0;
    lsu_wdata = 64'd0;
    d_rdata   = 64'd0;
    csr_wdata = 64'd0;
    @(posedge clk);
    #1;
    rst = 1'b0;

    // --- 1. Immediate sign-extension (U/I/S/B/J) ---
    instr = 32'h800000B7; #1; // LUI x1, 0x80000
    check64("LUI_signext", imm_ext, 64'hFFFF_FFFF_8000_0000);

    instr = 32'h80000097; #1; // AUIPC x1, 0x80000
    check64("AUIPC_signext", imm_ext, 64'hFFFF_FFFF_8000_0000);

    // --- 2. 64-bit shifts (6-bit shamt) ---
    instr = 32'h02109093; a = 64'h1; #1; // SLLI x1, x1, 33
    check64("SLLI_33", alu_res, 64'h0000_0002_0000_0000);

    instr = 32'h0200D093; a = 64'h8000_0000_0000_0000; #1; // SRLI x1, x1, 32
    check64("SRLI_32", alu_res, 64'h0000_0000_8000_0000);

    instr = 32'h4280D093; a = 64'h8000_0000_0000_0000; #1; // SRAI x1, x1, 40
    check64("SRAI_40", alu_res, 64'hFFFF_FFFF_FF80_0000);

    instr = 32'h002090B3; a = 64'h1; b = 64'd63; #1; // SLL x1, x1, x2 (shamt=63)
    check64("SLL_63", alu_res, 64'h8000_0000_0000_0000);

    // --- 3. 64-bit SLT / SLTU ---
    instr = 32'h0020A0B3; a = 64'hFFFF_FFFF_FFFF_FFFF; b = 64'd1; #1; // SLT (-1 < 1)
    check64("SLT_signed", alu_res, 64'd1);

    instr = 32'h0020B0B3; a = 64'hFFFF_FFFF_FFFF_FFFF; b = 64'd1; #1; // SLTU (MAX > 1)
    check64("SLTU_unsigned", alu_res, 64'd0);

    // --- 4. RV64I *W instructions ---
    instr = 32'h0010809B; a = 64'h0000_0000_7FFF_FFFF; #1; // ADDIW
    check64("ADDIW_wrap", alu_res, 64'hFFFF_FFFF_8000_0000);

    instr = 32'h002080BB; a = 64'h1234_5678_7FFF_FFFF; b = 64'hABCD_EF01_0000_0001; #1; // ADDW
    check64("ADDW_wrap", alu_res, 64'hFFFF_FFFF_8000_0000);

    instr = 32'h402080BB; a = 64'h0000_0001_0000_0000; b = 64'd1; #1; // SUBW
    check64("SUBW_neg", alu_res, 64'hFFFF_FFFF_FFFF_FFFF);

    instr = 32'h01F0909B; a = 64'd1; #1; // SLLIW by 31
    check64("SLLIW_31", alu_res, 64'hFFFF_FFFF_8000_0000);

    instr = 32'h0040D09B; a = 64'hFFFF_FFFF_8000_0000; #1; // SRLIW by 4
    check64("SRLIW_4", alu_res, 64'h0000_0000_0800_0000);

    instr = 32'h4040D09B; a = 64'h0000_0000_8000_0000; #1; // SRAIW by 4
    check64("SRAIW_4", alu_res, 64'hFFFF_FFFF_F800_0000);

    instr = 32'h002090BB; a = 64'd1; b = 64'd31; #1; // SLLW by 31
    check64("SLLW_31", alu_res, 64'hFFFF_FFFF_8000_0000);

    instr = 32'h0020D0BB; a = 64'hFFFF_FFFF_8000_0000; b = 64'd4; #1; // SRLW by 4
    check64("SRLW_4", alu_res, 64'h0000_0000_0800_0000);

    instr = 32'h4020D0BB; a = 64'h0000_0000_8000_0000; b = 64'd4; #1; // SRAW by 4
    check64("SRAW_4", alu_res, 64'hFFFF_FFFF_F800_0000);

    // --- 5. 64-bit Branches ---
    instr = 32'h00208063; a = 64'h1000_0000_0000_0001; b = 64'h2000_0000_0000_0001; #1; // BEQ (upper bits differ!)
    check64("BEQ_64bit_diff", {63'd0, branch_cond}, 64'd0);

    instr = 32'h0020C063; a = 64'hFFFF_FFFF_FFFF_FFFE; b = 64'd1; #1; // BLT (-2 < 1)
    check64("BLT_64bit", {63'd0, branch_cond}, 64'd1);

    // --- 6. 64-bit & sub-word Loads / Stores ---
    instr = 32'h0020B023; a = 64'h8000; lsu_wdata = 64'hDEAD_BEEF_CAFE_BABE; #1; // SD
    check64("SD_wstrb", {56'd0, d_wstrb}, 64'hFF);
    check64("SD_wdata", d_wdata, 64'hDEAD_BEEF_CAFE_BABE);

    instr = 32'h0000B083; a = 64'h8000; d_rdata = 64'hDEAD_BEEF_CAFE_BABE; #1; // LD
    check64("LD_rdata", lsu_rdata, 64'hDEAD_BEEF_CAFE_BABE);

    instr = 32'h0040E083; a = 64'h8000; d_rdata = 64'h8000_0001_1234_5678; #1; // LWU +4
    check64("LWU_hi", lsu_rdata, 64'h0000_0000_8000_0001);

    instr = 32'h0040A083; #1; // LW +4
    check64("LW_hi_signext", lsu_rdata, 64'hFFFF_FFFF_8000_0001);

    instr = 32'h00308083; a = 64'h8000; d_rdata = 64'h0000_0000_8012_3456; #1; // LB +3 (0x80)
    check64("LB_signext", lsu_rdata, 64'hFFFF_FFFF_FFFF_FF80);

    instr = 32'h0030C083; #1; // LBU +3 (0x80)
    check64("LBU_zeroext", lsu_rdata, 64'h0000_0000_0000_0080);

    // --- 7. 64-bit CSRs + ECALL / MRET ---
    instr = 32'h30509073; // CSRRW x0, mtvec, x1
    csr_wdata = 64'h0000_0001_0000_1000;
    @(posedge clk); #1;
    check64("CSR_mtvec_64", mtvec, 64'h0000_0001_0000_1000);

    instr = 32'h00000073; // ECALL at 64-bit PC
    pc = 64'h0000_0001_0000_0040;
    @(posedge clk); #1;
    check64("ECALL_mepc_64", mepc, 64'h0000_0001_0000_0040);

    $display("RV64I test suite: %0d passed, %0d failed", pass_cnt, fail_cnt);
    if (fail_cnt != 0) $fatal(1, "RV64I test suite failed");
    $finish;
end

endmodule
