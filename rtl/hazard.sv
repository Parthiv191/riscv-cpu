`timescale 1ns/1ps
// Hazard unit: forwarding, load-use stall, branch/jump flush

module hazard (
    input logic [4:0] rs1_d,
    input logic [4:0] rs2_d,
    input logic [4:0] rs1_e,
    input logic [4:0] rs2_e,
    input logic [4:0] rd_e,
    input logic [4:0] rd_m,
    input logic [4:0] rd_w,
    input logic reg_write_m,
    input logic reg_write_w,
    input logic load_e,
    input logic pc_taken_e,
    output logic [1:0] forward_a_e, // 00=regfile, 01=writeback, 10=memory
    output logic [1:0] forward_b_e,
    output logic stall_f,
    output logic stall_d,
    output logic flush_d,
    output logic flush_e
);

    logic load_stall;

    // Memory stage is checked first since it holds the newer value
    always_comb begin
        if (reg_write_m && rd_m != 5'd0 && rd_m == rs1_e)
            forward_a_e = 2'b10;
        else if (reg_write_w && rd_w != 5'd0 && rd_w == rs1_e)
            forward_a_e = 2'b01;
        else
            forward_a_e = 2'b00;

        if (reg_write_m && rd_m != 5'd0 && rd_m == rs2_e)
            forward_b_e = 2'b10;
        else if (reg_write_w && rd_w != 5'd0 && rd_w == rs2_e)
            forward_b_e = 2'b01;
        else
            forward_b_e = 2'b00;
    end

    // Load result isn't ready until memory, so the instruction right after has to wait a cycle
    assign load_stall = load_e && rd_e != 5'd0 && (rd_e == rs1_d || rd_e == rs2_d);

    assign stall_f = load_stall;
    assign stall_d = load_stall;

    // Taken branch/jump in execute means the 2 instructions behind it were fetched by mistake
    assign flush_d = pc_taken_e;
    assign flush_e = pc_taken_e || load_stall;

endmodule
