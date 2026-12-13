`include "cpu_defs.svh"

module um#(
    parameter string HEX_FILE = "programs/sum.hex",
    parameter int MEM_BYTES =131072,
    parameter int STRB_W = XLEN/8
  
)
    (
    input logic clk
    //PORT A: Instr_MEM
    input  logic [XLEN-1:0] if_addr, //incoming from PC
    output logic [31:0]     if_rdata,//outgoing instruction
    //PORT B: RAM
    input logic  d_we,  // write enable coming from CU        
    input logic [XLEN-1:0] d_addr,  //incoming addr from ALU
    input logic [XLEN-1:0] d_wdata, //data to write 
    input logic [STRB_W-1:0] d_wstrb, // byte enable for writing
    output logic [XLEN-1:0] d_rdata,// outgoing read out data
    );
//local parameters
localparam int DEPTH = MEM_BYTES/STRB_W;
localparam int AW = $clog2(DEPTH);// ROW no.
localparam int LSB = $clog2(STRB_W);//Column no.
// RAM Declaration
logic [XLEN-1:0] ram[0:DEPTH-1];

// Instruction Loading

initial begin
$readmemh(HEX_FILE, ram,0,((MEM_BYTES/4)/STRB_W)-1);
end


endmodule