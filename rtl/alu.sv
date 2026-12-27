`timescale 1ns/1ps
// 32-bit ALU

module alu (
    input logic [31:0] a,
    input logic [31:0] b,
    input logic [3:0] alu_op,
    output logic [31:0] result,
    output logic zero
);

    always_comb begin
        case (alu_op)
            4'b0000: result = a + b;
            4'b1000: result = a - b;
            4'b0001: result = a << b[4:0];
            4'b0010: result = {31'b0, $signed(a) < $signed(b)};
            4'b0011: result = {31'b0, a < b};
            4'b0100: result = a ^ b;
            4'b0101: result = a >> b[4:0];
            4'b1101: result = $signed(a) >>> b[4:0];
            4'b0110: result = a | b;
            4'b0111: result = a & b;
            4'b1010: result = b;
            default: result = 32'b0;
        endcase
    end

    assign zero = (result == 32'b0);

endmodule
