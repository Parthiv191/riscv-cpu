`timescale 1ns/1ps
// RV32M multiply/divide, funct3 picks the op

module muldiv (
    input logic [31:0] a,
    input logic [31:0] b,
    input logic [2:0] funct3,
    output logic [31:0] result
);

    logic [63:0] mul_ss;
    logic [63:0] mul_su;
    logic [63:0] mul_uu;
    logic div_zero;
    logic overflow;

    // Sign extending to 64 bits first makes a plain multiply give the right signed product
    assign mul_ss = {{32{a[31]}}, a} * {{32{b[31]}}, b};
    assign mul_su = {{32{a[31]}}, a} * {32'b0, b};
    assign mul_uu = {32'b0, a} * {32'b0, b};

    // RISC-V defines these instead of trapping
    assign div_zero = (b == 32'b0);
    assign overflow = (a == 32'h80000000 && b == 32'hFFFFFFFF); // -2^31 / -1

    always_comb begin
        case (funct3)
            3'b000: result = mul_ss[31:0]; // mul
            3'b001: result = mul_ss[63:32]; // mulh
            3'b010: result = mul_su[63:32]; // mulhsu
            3'b011: result = mul_uu[63:32]; // mulhu
            3'b100: begin // div
                if (div_zero)
                    result = 32'hFFFFFFFF;
                else if (overflow)
                    result = a;
                else
                    result = $signed(a) / $signed(b);
            end
            3'b101: result = div_zero ? 32'hFFFFFFFF : a / b; // divu
            3'b110: begin // rem
                if (div_zero)
                    result = a;
                else if (overflow)
                    result = 32'b0;
                else
                    result = $signed(a) % $signed(b);
            end
            default: result = div_zero ? a : a % b; // remu
        endcase
    end

endmodule
