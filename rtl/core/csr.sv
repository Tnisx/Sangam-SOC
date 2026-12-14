`include "cpu_defs.svh"
module csr (
    input  logic        clk,
    input  logic        rst,
    input  logic [11:0] csr_addr,
    input  logic [1:0]  funct3_lo,
    input  logic        csr_en,
    input  logic        ecall,
    input  logic        mret,
    input  logic        ebreak,
    input  logic [XLEN-1:0] pc,
    input  logic [XLEN-1:0] csr_wdata,
    input  logic        rs1_x0,
    output logic [XLEN-1:0] csr_rdata,
    output logic [XLEN-1:0] mtvec,
    output logic [XLEN-1:0] mepc
);

logic [XLEN-1:0] mscratch; // 0x340: Scratch register for machine trap handlers
logic [XLEN-1:0] mcause;   // 0x342: Trap cause code (e.g., 11=ecall, 3=ebreak)
logic [XLEN-1:0] mtval;    // 0x343: Trap-specific info (bad addr / faulting instr)
logic [XLEN-1:0] mstatus;  // 0x300: Machine status (MIE, MPIE, MPP)
logic [XLEN-1:0] csr_new;  // Next value to write to selected CSR
logic        mie;          // mstatus[3]: Machine global interrupt enable
logic        mpie;         // mstatus[7]: Previous MIE saved on trap entry
logic        csr_we;       // Effective CSR write enable

// CSRRS/CSRRC with rs1==x0 (or uimm==0) are read-only and must not write
assign csr_we = csr_en && !(funct3_lo[1] && rs1_x0);

always_comb begin
    case (funct3_lo)
        2'b01:   csr_new = csr_wdata;               // CSRRW / CSRRWI: write
        2'b10:   csr_new = csr_rdata | csr_wdata;   // CSRRS / CSRRSI: set bits
        2'b11:   csr_new = csr_rdata & (~csr_wdata); // CSRRC / CSRRCI: clear bits
        default: csr_new = csr_rdata;
    endcase
end

// mstatus layout: MPP=2'b11 (M-mode, bits 12:11), MPIE (bit 7), MIE (bit 3)
assign mstatus = {{(XLEN-13){1'd0}}, 2'b11, 3'd0, mpie, 3'd0, mie, 3'd0};

always_ff @(posedge clk) begin
    if (rst) begin
        mtvec    <= XLEN'(0);
        mepc     <= XLEN'(0);
        mscratch <= XLEN'(0);
        mcause   <= XLEN'(0);
        mtval    <= XLEN'(0);
        mie      <= 1'b0;
        mpie     <= 1'b0;
    end else if (csr_we) begin
        case (csr_addr)
            12'h300: begin // mstatus
                mie  <= csr_new[3];
                mpie <= csr_new[7];
            end
            12'h305: mtvec    <= csr_new; // Trap handler base address
            12'h340: mscratch <= csr_new; // Trap handler scratch register
            12'h341: mepc     <= csr_new; // Exception PC (return target for mret)
            12'h342: mcause   <= csr_new; // Trap cause code
            12'h343: mtval    <= csr_new; // Trap value
            default: ;
        endcase
    end else if (ecall) begin // M-mode environment call (cause 11)
        mepc   <= pc;
        mcause <= XLEN'(11);
        mtval  <= XLEN'(0);
        mpie   <= mie;
        mie    <= 1'b0;
    end else if (ebreak) begin // Breakpoint exception (cause 3)
        mepc   <= pc;
        mcause <= XLEN'(3);
        mtval  <= XLEN'(0);
        mpie   <= mie;
        mie    <= 1'b0;
    end else if (mret) begin // Return from M-mode trap: restore MIE
        mie  <= mpie;
        mpie <= 1'b1;
    end
end

always_comb begin
    case (csr_addr)
        12'h300: csr_rdata = mstatus;
        12'h305: csr_rdata = mtvec;
        12'h340: csr_rdata = mscratch;
        12'h341: csr_rdata = mepc;
        12'h342: csr_rdata = mcause;
        12'h343: csr_rdata = mtval;
        default: csr_rdata = XLEN'(0);
    endcase
end

endmodule
