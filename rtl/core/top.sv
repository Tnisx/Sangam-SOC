`include "cpu_defs.svh"

module top #(
    parameter string HEX_FILE = "programs/print.hex"
) (
    input  logic            clk,
    input  logic            rst,
    output logic [XLEN-1:0] pc_debug,
    output logic [XLEN-1:0] result_debug
);
// Pipeline Register
if_id_t if_id;
id_ex_t id_ex;
ex_mem_t ex_mem;
mem_wb_t mem_wb;

// PC / Fetch
logic [XLEN-1:0]     pc, pc_next, pc_4;
logic [31:0]         instr;

// Control / Branch
ctrl_t               ctrl;
logic                branch_cond;
logic                branch_taken;

// Datapath
logic [XLEN-1:0]     rdata1, rdata2, imm_ext;
logic [XLEN-1:0]     result;
logic [XLEN-1:0]     auipc_val;
logic [XLEN-1:0]     ex_pc_4, ex_val;
logic [XLEN-1:0]     fw_rs1,fw_rs2;
logic [1:0]          id_fwd_rs1, id_fwd_rs2;

// CSR / Trap
logic [XLEN-1:0]     csr_rdata;
logic [XLEN-1:0]     mtvec, mepc;

// Memory / LSU
logic                d_we;
logic [XLEN-1:0]     d_addr, d_wdata, d_rdata,ex_addr;
logic [(XLEN/8)-1:0] d_wstrb;
logic [XLEN-1:0]     mem_rdata;
logic [2:0]          ex_byte_off;

// Hazard Unit Logic
logic ex_redirect;
logic pc_en;
logic if_en;
logic if_id_en;
logic if_id_flush;
logic id_ex_flush;


// IF stage (Fetch)
assign pc_4 = pc + XLEN'(4);

pc_reg toppc (
    .en     (pc_en),
    .clk    (clk),
    .rst    (rst),
    .pc_next(pc_next),
    .pc     (pc)
);

// Unified memory: Port A = IF fetch, Port B = EX request / MEM data return
unified_mem #(.HEX_FILE(HEX_FILE)) topum (
    .if_en   (if_en),
    .clk     (clk),
    .if_addr (pc),
    .if_rdata(instr),
    .d_we    (d_we),
    .d_addr  (d_addr),
    .d_wdata (d_wdata),
    .d_wstrb (d_wstrb),
    .d_rdata (d_rdata)
);


// ID stage (Decode)
assign auipc_val=if_id.pc+imm_ext;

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

// ID read / WB write
regfile topreg (
    .clk   (clk),
    .we    (mem_wb.valid && mem_wb.we),
    .rs1   (instr[19:15]),
    .rs2   (instr[24:20]),
    .rd    (mem_wb.rd),
    .ddata (mem_wb.wb_data),
    .rdata1(rdata1),
    .rdata2(rdata2)
);

// Precompute EX forwarding selects in ID (registered into id_ex)
always_comb begin
    // rs1
    if (id_ex.valid && id_ex.ctrl.we && !id_ex.ctrl.mem_to_reg && (id_ex.rd != 5'd0) && (id_ex.rd == instr[19:15]))
        id_fwd_rs1 = 2'b01;
    else if (ex_mem.valid && ex_mem.we && (ex_mem.rd != 5'd0) && (ex_mem.rd == instr[19:15]))
        id_fwd_rs1 = 2'b10;
    else
        id_fwd_rs1 = 2'b00;

    // rs2
    if (id_ex.valid && id_ex.ctrl.we && !id_ex.ctrl.mem_to_reg && (id_ex.rd != 5'd0) && (id_ex.rd == instr[24:20]))
        id_fwd_rs2 = 2'b01;
    else if (ex_mem.valid && ex_mem.we && (ex_mem.rd != 5'd0) && (ex_mem.rd == instr[24:20]))
        id_fwd_rs2 = 2'b10;
    else
        id_fwd_rs2 = 2'b00;
end


// EX stage (Execute)
// Forwarding mux (selects registered from ID)
always_comb begin
    case (id_ex.fwd_rs1)
        2'b01:   fw_rs1 = ex_mem.ex_val;
        2'b10:   fw_rs1 = mem_wb.wb_data;
        default: fw_rs1 = id_ex.rdata1;
    endcase

    case (id_ex.fwd_rs2)
        2'b01:   fw_rs2 = ex_mem.ex_val;
        2'b10:   fw_rs2 = mem_wb.wb_data;
        default: fw_rs2 = id_ex.rdata2;
    endcase
end

assign ex_addr      = fw_rs1 +id_ex.imm_ext;
assign ex_pc_4      = id_ex.pc + XLEN'(4);
assign ex_val       = id_ex.ctrl.csr_en                   ? csr_rdata     :
                      (id_ex.ctrl.jal || id_ex.ctrl.jalr) ? ex_pc_4       :
                      id_ex.ctrl.lui                      ? id_ex.imm_ext :
                      id_ex.ctrl.auipc                    ? id_ex.target  :
                                                            result;

alu topalu (
    .a      (fw_rs1),
    .b      (id_ex.ctrl.alu_src ? id_ex.imm_ext: fw_rs2),
    .op     (id_ex.ctrl.alu_op),
    .word_op(id_ex.ctrl.word_op),
    .result (result)
);

branch_man topbranch (
    .in         (id_ex.funct3),
    .rs1        (fw_rs1),
    .rs2        (fw_rs2),
    .branch_cond(branch_cond)
);

csr topcsr (
    .clk      (clk),
    .rst      (rst),
    .csr_addr (id_ex.csr_addr),
    .funct3_lo(id_ex.funct3[1:0]),
    .csr_en   (id_ex.valid && id_ex.ctrl.csr_en),
    .ecall    (id_ex.valid && id_ex.ctrl.ecall),
    .mret     (id_ex.valid && id_ex.ctrl.mret),
    .ebreak   (id_ex.valid && id_ex.ctrl.ebreak),
    .pc       (id_ex.pc),
    .csr_wdata(id_ex.funct3[2] == 1'b0 ? fw_rs1 : XLEN'(id_ex.rs1)),
    .rs1_x0   (id_ex.rs1 == 5'd0),
    .csr_rdata(csr_rdata),
    .mtvec    (mtvec),
    .mepc     (mepc)
);

assign branch_taken = id_ex.valid && id_ex.ctrl.branch && branch_cond;
assign ex_redirect = id_ex.valid && (
        id_ex.ctrl.jal    ||
        id_ex.ctrl.jalr   ||
        branch_taken      ||
        id_ex.ctrl.ecall  ||
        id_ex.ctrl.ebreak ||
        id_ex.ctrl.mret
    );

always_comb begin
    if (id_ex.valid && id_ex.ctrl.jal)
        pc_next = id_ex.target;
    else if (id_ex.valid && id_ex.ctrl.jalr)
        pc_next = {ex_addr[XLEN-1:1], 1'b0};
    else if (branch_taken)
        pc_next = id_ex.target;
    else if (id_ex.valid && (id_ex.ctrl.ecall || id_ex.ctrl.ebreak))
        pc_next = mtvec;
    else if (id_ex.valid && id_ex.ctrl.mret)
        pc_next = mepc;
    else
        pc_next = pc_4;
end


// EX/MEM stage (Load/Store Unit)
lsu toplsu (
    // EX-stage: store request + byte offset
    .ex_mem_write    (id_ex.valid && id_ex.ctrl.mem_write),
    .ex_lsmem        (id_ex.ctrl.lsmem),
    .ex_addr         (ex_addr),
    .ex_wdata        (fw_rs2),
    .ex_byte_off     (ex_byte_off),
    // Unified memory Port B
    .d_we            (d_we),
    .d_addr          (d_addr),
    .d_wdata         (d_wdata),
    .d_wstrb         (d_wstrb),
    // MEM-stage: load return alignment
    .mem_to_reg      (ex_mem.valid && ex_mem.mem_to_reg),
    .mem_lsmem       (ex_mem.lsmem),
    .mem_lsmem_signed(ex_mem.lsmem_signed),
    .mem_byte_off    (ex_mem.byte_off),
    .d_rdata         (d_rdata),
    .rdata           (mem_rdata)
);


// Hazard Unit
hazard_unit tophazard (
    .if_id_valid(if_id.valid),
    .id_rs1(instr[19:15]),
    .id_rs2(instr[24:20]),
    .id_ex_valid(id_ex.valid),
    .id_ex_mem_to_reg(id_ex.ctrl.mem_to_reg),
    .id_ex_rd(id_ex.rd),
    .ex_redirect(ex_redirect),
    .pc_en(pc_en),
    .if_en(if_en),
    .if_id_en(if_id_en),
    .if_id_flush(if_id_flush),
    .id_ex_flush(id_ex_flush)
);


// Debug Outputs
assign pc_debug     = pc;
assign result_debug = result;


// Pipeline Flow
always_ff@(posedge clk)begin : PipelineFlow
if(rst)begin
    if_id<=0;
    id_ex<=0;
    ex_mem<=0;
    mem_wb<=0;
end

else begin
    // IF -> IF/ID
    if (if_id_flush) begin
        if_id <= '0;
    end
    else if (if_id_en) begin
        if_id.valid <= 1'b1;
        if_id.pc    <= pc;
    end

    // ID -> ID/EX
    if (id_ex_flush) begin
        id_ex <= '0;
    end
    else begin
        id_ex.valid<=if_id.valid;
        id_ex.pc<=if_id.pc;
        id_ex.rdata1<=rdata1;
        id_ex.rdata2<=rdata2;
        id_ex.imm_ext<=imm_ext;
        id_ex.target<=auipc_val;
        id_ex.rs1<=instr[19:15];
        id_ex.rs2<=instr[24:20];
        id_ex.rd<=instr[11:7];
        id_ex.funct3<=instr[14:12];
        id_ex.csr_addr<=instr[31:20];
        id_ex.fwd_rs1<=id_fwd_rs1;
        id_ex.fwd_rs2<=id_fwd_rs2;
        id_ex.ctrl<=ctrl;
    end

    // EX -> EX/MEM
    ex_mem.valid<=id_ex.valid;
    ex_mem.we<=id_ex.ctrl.we;
    ex_mem.mem_to_reg<=id_ex.ctrl.mem_to_reg;
    ex_mem.lsmem<=id_ex.ctrl.lsmem;
    ex_mem.lsmem_signed<=id_ex.ctrl.lsmem_signed;
    ex_mem.ex_val<=ex_val;
    ex_mem.byte_off<=ex_byte_off;
    ex_mem.rd<=id_ex.rd;

    // MEM -> MEM/WB
    mem_wb.valid<=ex_mem.valid;
    mem_wb.we<=ex_mem.we;
    mem_wb.wb_data<=ex_mem.mem_to_reg ? mem_rdata : ex_mem.ex_val;
    mem_wb.rd<=ex_mem.rd;
end
end

endmodule
