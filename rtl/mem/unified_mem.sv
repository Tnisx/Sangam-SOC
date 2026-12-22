`include "cpu_defs.svh"

module unified_mem#(
    parameter string HEX_FILE = "programs/sum.hex",
    parameter int MEM_BYTES =131072,
    parameter int STRB_W = XLEN/8,
    parameter logic [XLEN-1:0] TEXT_END = 64'h0000_0000_0000_8000// 32KiB limit for Instructions
  
)
    (
    input logic clk,
    //PORT A: Instr_MEM
    input  logic            if_en,
    input  logic [XLEN-1:0] if_addr, //incoming from PC
    output logic [31:0]     if_rdata,//outgoing instruction
    //PORT B: RAM
    input logic  d_we,  // write enable coming from CU        
    input logic [XLEN-1:0] d_addr,  //incoming addr from ALU
    input logic [XLEN-1:0] d_wdata, //data to write 
    input logic [STRB_W-1:0] d_wstrb, // byte enable for writing
    output logic [XLEN-1:0] d_rdata// outgoing read out data
    );
//local parameters
localparam int DEPTH = MEM_BYTES/STRB_W;
localparam int AW = $clog2(DEPTH);// ROW no.bit representaion
localparam int LSB = $clog2(STRB_W);//Column no. bit representation
// RAM Declaration
logic [XLEN-1:0] ram[0:DEPTH-1];
logic [AW-1:0] if_idx;//instruction fetch index
logic [AW-1:0] d_idx;// data read and write index

//Index Declaration
assign if_idx = if_addr[AW+LSB-1 : LSB];//instruction fetch index
assign  d_idx = d_addr [AW+LSB-1 : LSB];//data index

// PORT A Writing(instruction loading)
logic [31:0] hex_init [0:(MEM_BYTES/4)-1];

initial begin
    for (int j = 0; j < DEPTH; j++) ram[j] = '0;
    for (int j = 0; j < (MEM_BYTES/4); j++) hex_init[j] = 32'd0;
`ifndef SYNTHESIS
    begin
        string hex_path;
        if ($value$plusargs("HEX=%s", hex_path))
            $readmemh(hex_path, hex_init);
        else
            $readmemh(HEX_FILE, hex_init);
    end
`else
    $readmemh(HEX_FILE, hex_init);
`endif
    for (int j = 0; j < (MEM_BYTES/4); j++) begin
        if (j[0])
            ram[j >> 1][63:32] = hex_init[j];
        else
            ram[j >> 1][31:0]  = hex_init[j];
    end
end

//PORT A readouts
logic [XLEN-1:0] if_rfull;
logic if_half;

always_ff@(posedge clk)begin : instruction_read
if(if_en)begin
   if_rfull<=ram[if_idx];
   if_half<= if_addr[2];//every other address will be accessing [63:32]
end
end

assign if_rdata = if_half?if_rfull[63:32]:if_rfull[31:0];

// PORT B
logic d_inram;
logic d_writable;
assign d_inram = (d_addr<XLEN'(MEM_BYTES));
assign d_writable = (d_inram)&(d_addr>=TEXT_END);
always_ff@(posedge clk)begin: writeread
if(d_we&d_writable)begin
    for(int i=0;i<STRB_W;i=i+1)begin
        if(d_wstrb[i])begin
            ram[d_idx][8*i +:8]<= d_wdata[8*i +:8];
        end
    end
end
d_rdata <= ram[d_idx];

end

endmodule
