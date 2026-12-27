`timescale 1ns/1ps

module tb_muldiv;

    logic [31:0] a;
    logic [31:0] b;
    logic [2:0] funct3;
    logic [31:0] result;

    muldiv dut(.*);

    int errors = 0;

    task automatic check(
        input string name,
        input [31:0] a_in,
        input [31:0] b_in,
        input [2:0] f3_in,
        input [31:0] result_exp
    );

        a = a_in;
        b = b_in;
        funct3 = f3_in;
        #1;

        assert(result === result_exp) else begin
            errors += 1;
            $error("FAIL [%0s] Expected: [%08h] Actual: [%08h]", name, result_exp, result);
        end
    endtask

    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, tb_muldiv);

        // Multiply
        check("mul", 32'd6, 32'd7, 3'b000, 32'd42);
        check("mul neg", -32'sd7, 32'd3, 3'b000, -32'sd21);
        check("mulh", -32'sd7, 32'd3, 3'b001, 32'hFFFFFFFF);
        check("mulhsu", -32'sd7, 32'd3, 3'b010, 32'hFFFFFFFF);
        check("mulhu", 32'hFFFFFFFF, 32'hFFFFFFFF, 3'b011, 32'hFFFFFFFE);

        // Divide
        check("div", 32'd20, 32'd3, 3'b100, 32'd6);
        check("div neg", -32'sd20, 32'd3, 3'b100, -32'sd6);
        check("divu", 32'hFFFFFFFF, 32'd2, 3'b101, 32'h7FFFFFFF);
        check("rem", 32'd20, 32'd3, 3'b110, 32'd2);
        check("rem neg", -32'sd20, 32'd3, 3'b110, -32'sd2);
        check("remu", 32'hFFFFFFFF, 32'd10, 3'b111, 32'd5);

        // Divide by zero
        check("div by 0", 32'd20, 32'd0, 3'b100, 32'hFFFFFFFF);
        check("divu by 0", 32'd20, 32'd0, 3'b101, 32'hFFFFFFFF);
        check("rem by 0", 32'd20, 32'd0, 3'b110, 32'd20);
        check("remu by 0", 32'd20, 32'd0, 3'b111, 32'd20);

        // Overflow (-2^31 / -1)
        check("div overflow", 32'h80000000, 32'hFFFFFFFF, 3'b100, 32'h80000000);
        check("rem overflow", 32'h80000000, 32'hFFFFFFFF, 3'b110, 32'd0);

        if (errors == 0)
            $display("PASS");
        else
            $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule
