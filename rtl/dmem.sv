`timescale 1ns/1ps
// Data memory, 64KB, word access only

module dmem (
    input logic clk,
    input logic we,
    input logic [31:0] addr, // only addr[15:2] is used
    input logic [31:0] wdata,
    output logic [31:0] rdata
);

    logic [31:0] mem [16383:0];

    initial begin
        for (int i = 0; i < 16384; i++)
            mem[i] = 32'd0;
    end

    assign rdata = mem[addr[15:2]];

    always_ff @(posedge clk) begin
        if (we)
            mem[addr[15:2]] <= wdata;
    end

endmodule
