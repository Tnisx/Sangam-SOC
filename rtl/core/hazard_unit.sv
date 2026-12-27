module hazard_unit (
    // From IF/ID & ID (consumer check)
    input  logic       if_id_valid,
    input  logic [4:0] id_rs1,
    input  logic [4:0] id_rs2,

    // From ID/EX (load-use producer + control redirect)
    input  logic       id_ex_valid,
    input  logic       id_ex_mem_to_reg,
    input  logic [4:0] id_ex_rd,
    input  logic       ex_redirect,

    // Hazard control outputs
    output logic       pc_en,
    output logic       if_en,
    output logic       if_id_en,
    output logic       if_id_flush,
    output logic       id_ex_flush
);
 
 logic load_use_stall;
 assign load_use_stall = (id_ex_valid && id_ex_mem_to_reg && (id_ex_rd != 5'd0) 
                          && (id_ex_rd==id_rs1 || id_ex_rd==id_rs2) && if_id_valid);// LOAD in EX and IF/ID wants the register with LOAD so 1 cycle stall


 assign pc_en       = ex_redirect || !load_use_stall;
 assign if_en       = ex_redirect || !load_use_stall;
 assign if_id_en    = ex_redirect || !load_use_stall;
 assign if_id_flush = ex_redirect;
 assign id_ex_flush = ex_redirect ||  load_use_stall;
 


endmodule
