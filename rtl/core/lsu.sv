`include "cpu_defs.svh"

module lsu #(
    parameter int STRB_W = XLEN / 8,
    localparam int OFF_W = $clog2(STRB_W)
) (
    // EX-stage: store request + byte offset for EX/MEM register
    input  logic              ex_mem_write,
    input  logic [1:0]        ex_lsmem,
    input  logic [XLEN-1:0]   ex_addr,
    input  logic [XLEN-1:0]   ex_wdata,       // already forwarded rs2 in EX
    output logic [OFF_W-1:0]  ex_byte_off,

    // Unified memory Port B interface (driven from EX)
    output logic              d_we,
    output logic [XLEN-1:0]   d_addr,
    output logic [XLEN-1:0]   d_wdata,
    output logic [STRB_W-1:0] d_wstrb,

    // MEM-stage: load return alignment (uses d_rdata + latched offset)
    input  logic              mem_to_reg,
    input  logic [1:0]        mem_lsmem,
    input  logic              mem_lsmem_signed,
    input  logic [OFF_W-1:0]  mem_byte_off,
    input  logic [XLEN-1:0]   d_rdata,
    output logic [XLEN-1:0]   rdata
);
    logic [XLEN-1:0] shifted;

    // EX store path
    assign ex_byte_off = ex_addr[OFF_W-1:0];
    assign d_addr      = ex_addr;
    assign d_we        = ex_mem_write;
    assign d_wdata     = ex_wdata << (ex_byte_off * 8);

    always_comb begin : Store
        d_wstrb = '0;
        if (ex_mem_write) begin
            case (ex_lsmem)
                2'b00:   d_wstrb = STRB_W'(8'h01) << ex_byte_off; // SB
                2'b01:   d_wstrb = STRB_W'(8'h03) << ex_byte_off; // SH
                2'b10:   d_wstrb = STRB_W'(8'h0F) << ex_byte_off; // SW
                2'b11:   d_wstrb = {STRB_W{1'b1}};                // SD
                default: d_wstrb = '0;
            endcase
        end
    end

    // MEM load path
    assign shifted = d_rdata >> (mem_byte_off * 8);

    always_comb begin : Load
        rdata = '0;
        if (mem_to_reg) begin
            case (mem_lsmem)
                2'b00:   rdata = mem_lsmem_signed ? {{(XLEN-8){shifted[7]}},   shifted[7:0]}   : {{(XLEN-8){1'b0}},  shifted[7:0]};  // LB / LBU
                2'b01:   rdata = mem_lsmem_signed ? {{(XLEN-16){shifted[15]}}, shifted[15:0]}  : {{(XLEN-16){1'b0}}, shifted[15:0]}; // LH / LHU
                2'b10:   rdata = mem_lsmem_signed ? {{(XLEN-32){shifted[31]}}, shifted[31:0]}  : {{(XLEN-32){1'b0}}, shifted[31:0]}; // LW / LWU
                2'b11:   rdata = shifted;                                                                                          // LD
                default: rdata = '0;
            endcase
        end
    end
endmodule
