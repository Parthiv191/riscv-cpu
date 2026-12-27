`timescale 1ns/1ps

module tb_imem;

    logic [31:0] addr;
    logic [31:0] instr;

    // Path is relative to where you run the sim
    imem #(.MEMFILE("programs/t01_addi.mem")) dut(.*);

    int errors = 0;

    task automatic read_check(
        input string name,
        input [31:0] addr_in,
        input [31:0] instr_exp
    );

        addr = addr_in;
        #1;

        assert(instr === instr_exp) else begin
            errors += 1;
            $error("FAIL [%0s] Expected: [%08h] Actual: [%08h]", name, instr_exp, instr);
        end
    endtask

    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, tb_imem);

        // Program loaded from file
        read_check("Word 0", 32'h0, 32'h00700093);
        read_check("Word 1", 32'h4, 32'h00008133);
        read_check("Word 2", 32'h8, 32'h00508193);
        read_check("Word 3", 32'hC, 32'h00308233);
        read_check("Word 4", 32'h10, 32'h0000006F);

        // Word addressing
        read_check("Byte offset 1", 32'h1, 32'h00700093);
        read_check("Byte offset 3", 32'h7, 32'h00008133);

        // Address wrap-around
        read_check("Alias", 32'h10004, 32'h00008133);

        // Last address, written straight into the DUT's array
        // Only safe after time 0, otherwise it races $readmemh in imem's initial block
        dut.mem[16383] = 32'hDEADBEEF;
        read_check("Last word", 32'hFFFC, 32'hDEADBEEF);

        if (errors == 0)
            $display("PASS");
        else
            $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule
