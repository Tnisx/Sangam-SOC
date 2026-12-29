`ifndef CPU_DEFS_SVH
`define CPU_DEFS_SVH

typedef enum logic [3:0] {
    ALU_ADD, ALU_SUB, ALU_AND, ALU_OR,
    ALU_XOR, ALU_SLL, ALU_SRL, ALU_SRA,
    ALU_SLT, ALU_SLTU
} alu_op_t;

typedef struct packed {
    logic        alu_src;
    logic        we;
    alu_op_t     alu_op;
    logic        word_op;
    logic        mem_write;
    logic        mem_to_reg;
    logic        branch;
    logic        jal;
    logic        jalr;
    logic        lui;
    logic        auipc;
    logic [1:0]  lsmem;
    logic        lsmem_signed;
    logic        csr_en;
    logic        ecall;
    logic        mret;
    logic        ebreak;
} ctrl_t;

// Parameter for 32/64bit (Defaults to 64)
`ifndef XLEN
    `define XLEN 64
`endif
localparam int XLEN = `XLEN;

//Pipeline Registers
typedef struct packed {
    logic            valid;
    logic [XLEN-1:0] pc;          // PC of the fetched instruction (instr comes from unified_mem Port A)
} if_id_t;

typedef struct packed {
    logic            valid;
    logic [XLEN-1:0] pc;
    logic [XLEN-1:0] rdata1;      // rs1 value (after WB->ID bypass)
    logic [XLEN-1:0] rdata2;      // rs2 value (after WB->ID bypass)
    logic [XLEN-1:0] imm_ext;
    logic [XLEN-1:0] target;
    logic [4:0]      rs1;         // Needed in EX for forwarding & CSR uimm/x0 check
    logic [4:0]      rs2;         // Needed in EX for forwarding & store data
    logic [4:0]      rd;
    logic [2:0]      funct3;      // Needed in EX for branch_man & CSR funct3_lo
    logic [11:0]     csr_addr;    // Needed in EX for csr.sv
    logic [1:0]      fwd_rs1;     // 00=id_ex.rdata1, 01=ex_mem.ex_val, 10=mem_wb.wb_data
    logic [1:0]      fwd_rs2;     // 00=id_ex.rdata2, 01=ex_mem.ex_val, 10=mem_wb.wb_data
    ctrl_t           ctrl;        // Full decoded control bundle (consumed mainly in EX)
} id_ex_t;

typedef struct packed {
    logic            valid;
    logic            we;          // Regfile write enable (WB + forwarding)
    logic            mem_to_reg;  // 1 = load from unified_mem Port B, 0 = use ex_val
    logic [1:0]      lsmem;       // Load width in MEM (byte_off/store already handled in EX)
    logic            lsmem_signed;// Sign extend load in MEM
    logic [XLEN-1:0] ex_val;      // Pre muxed EX result (ALU / LUI / AUIPC / PC+4 / CSR)
    logic [2:0]      byte_off;    // Registered alu_result[2:0] for MEM load shift/slice
    logic [4:0]      rd;
} ex_mem_t;

typedef struct packed {
    logic            valid;
    logic            we;          // Regfile write enable (WB + WB->ID bypass)
    logic [XLEN-1:0] wb_data;     // Final value (mem_to_reg ? mem_rdata : ex_val)
    logic [4:0]      rd;
} mem_wb_t;




`endif
