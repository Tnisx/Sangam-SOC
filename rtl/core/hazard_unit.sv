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

    // TODO: Detect load-use hazard (load in EX, consumer in ID)

    // TODO: Drive pc_en, if_en, if_id_en, if_id_flush, id_ex_flush
    //       (ex_redirect takes priority over load_use_stall)

endmodule
