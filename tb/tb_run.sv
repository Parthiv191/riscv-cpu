`timescale 1ns/1ps

module tb_run #(parameter [8*32-1:0] MEMFILE = "program.mem");

    // Clock
    logic clk;
    initial clk = 1'b0;
    always #5 clk = ~clk;

    logic rst;
    logic [31:0] debug_pc;
    logic [31:0] debug_instr;

    riscv_top #(.MEMFILE(MEMFILE)) dut(.*);

    default clocking cb @(posedge clk);
        default input #1step output #1;
        /* verilator lint_off UNUSEDSIGNAL */
        /* verilator lint_off UNDRIVEN */
        output rst;
        input  debug_instr, debug_pc;
        /* verilator lint_on UNDRIVEN */
        /* verilator lint_on UNUSEDSIGNAL */
    endclocking

    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, tb_run);

        // Hold reset for 2 cb edges
        cb.rst <= 1'b1;
        ##2;
        cb.rst <= 1'b0;

        // Wait 300 cb edges
        ##300;

        $display("final pc = %0d, final instr = 0x%08h", cb.debug_pc, cb.debug_instr);
        for (int i = 1; i < 32; i++) begin
            $display("x%0d = %0d (0x%08h)", i, $signed(dut.regfile_inst.regs[i]), dut.regfile_inst.regs[i]);
        end

        $finish;
    end

endmodule
