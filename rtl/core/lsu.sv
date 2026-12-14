`include "cpu_defs.svh"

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
