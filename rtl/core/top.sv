`include "cpu_defs.svh"

module top #(
    parameter string HEX_FILE = "programs/print.hex"
) (
    input  logic            clk,
    input  logic            rst,
    output logic [XLEN-1:0] pc_debug,
    output logic [XLEN-1:0] result_debug
);

// PC / Fetch
logic [XLEN-1:0]     pc, pc_next, pc_4;
logic [31:0]         instr;

// Control / Branch
ctrl_t               ctrl;
logic                zero;
logic                branch_cond;
logic                branch_taken;

// Datapath
logic [XLEN-1:0]     rdata1, rdata2, imm_ext;
logic [XLEN-1:0]     result;
logic [XLEN-1:0]     auipc_val;

// CSR / Trap
logic [XLEN-1:0]     csr_rdata;
logic [XLEN-1:0]     mtvec, mepc;

// Memory / LSU
logic                d_we;
logic [XLEN-1:0]     d_addr, d_wdata, d_rdata;
logic [(XLEN/8)-1:0] d_wstrb;
logic [XLEN-1:0]     mem_rdata;
logic [2:0]          ex_byte_off;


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

lsu toplsu (
    // EX-stage: store request + byte offset
    .ex_mem_write    (ctrl.mem_write),
    .ex_lsmem        `include "cpu_defs.svh"

module lsu #(
    parameter int STRB_W = XLEN / 8
) (
    // Core / Control interface
    input  logic              mem_write,
    input  logic              mem_to_reg,
    input  logic [1:0]        lsmem,
    input  logic              lsmem_signed,
    input  logic [XLEN-1:0]   addr,
    input  logic [XLEN-1:0]   wdata,
    output logic [XLEN-1:0]   rdata,

    // Unified memory Port B interface
    input  logic [XLEN-1:0]   d_rdata,
    output logic              d_we,
    output logic [XLEN-1:0]   d_addr,
    output logic [XLEN-1:0]   d_wdata,
    output logic [STRB_W-1:0] d_wstrb
    
);
// Logic Declarations
logic [$clog2(STRB_W)-1:0] byte_off;// use to shift the data 
logic [XLEN-1:0] shifted;//the 0 aligned data for slicing

// Store (SB,SH,SW,SD)
assign byte_off = addr[2:0];
always_comb begin : Store
d_wstrb = 8'd0;
if(mem_write)begin
    case(lsmem)
    2'b00:d_wstrb = 8'b0000_0001 <<byte_off;//SB
    2'b01:d_wstrb = 8'b0000_0011 <<byte_off;//SH
    2'b10:d_wstrb = 8'b0000_1111 <<byte_off;//SW
    2'b11:d_wstrb = 8'b1111_1111; //SD
    endcase

end
end

//Load (LB,LH,LW,LD with unsigned counterparts)
 
assign shifted = d_rdata >> (byte_off * 8);// shifts so that the loading data is 0 indexed
always_comb begin : Load
rdata ='0;
if(mem_to_reg)begin
      case (lsmem)
        2'b00: rdata = lsmem_signed ? {{(XLEN-8){shifted[7]}},   shifted[7:0]}   : {{(XLEN-8){1'b0}},  shifted[7:0]};  // LB / LBU
        2'b01: rdata = lsmem_signed ? {{(XLEN-16){shifted[15]}}, shifted[15:0]}  : {{(XLEN-16){1'b0}}, shifted[15:0]}; // LH / LHU
        2'b10: rdata = lsmem_signed ? {{(XLEN-32){shifted[31]}}, shifted[31:0]}  : {{(XLEN-32){1'b0}}, shifted[31:0]}; // LW / LWU
        2'b11: rdata = shifted;                                                                                    // LD
    endcase
end
    
end
assign d_wdata = wdata <<(byte_off*8);//shifts the data to the points where its needed *8 cause we need to shift bytes
assign d_we = mem_write;
assign d_addr = addr;

endmodule
(ctrl.lsmem),
    .ex_addr         (result),
    .ex_wdata        (rdata2),
    .ex_byte_off     (ex_byte_off),
    // Unified memory Port B
    .d_we            (d_we),
    .d_addr          (d_addr),
    .d_wdata         (d_wdata),
    .d_wstrb         (d_wstrb),
    // MEM-stage: load return alignment (wire to ex_mem.when pipelined)
    .mem_to_reg      (ctrl.mem_to_reg),
    .mem_lsmem       (ctrl.lsmem),
    .mem_lsmem_signed(ctrl.lsmem_signed),
    .mem_byte_off    (ex_byte_off),
    .d_rdata         (d_rdata),
    .rdata           (mem_rdata)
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
