`timescale 1ns/1ps

module tb_top #(parameter [8*32-1:0] MEMFILE = "program.mem");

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

    int errors = 0;

    task automatic reg_check(
        input string name,
        input [4:0] reg_addr,
        input [31:0] reg_exp
    );

        assert(dut.regfile_inst.regs[reg_addr] === reg_exp) else begin
            errors += 1;
            $error("FAIL [%0s] x%0d Expected: [%08h] Actual: [%08h]", name, reg_addr, reg_exp, dut.regfile_inst.regs[reg_addr]);
        end
    endtask

    // word_addr is the mem[] index, not the byte address
    task automatic mem_check(
        input string name,
        input [31:0] word_addr,
        input [31:0] mem_exp
    );

        assert(dut.dmem_inst.mem[word_addr] === mem_exp) else begin
            errors += 1;
            $error("FAIL [%0s] mem[%0d] Expected: [%08h] Actual: [%08h]", name, word_addr, mem_exp, dut.dmem_inst.mem[word_addr]);
        end
    endtask

    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, tb_top);

        // Hold reset for 2 cb edges
        cb.rst <= 1'b1;
        ##2;

        // Preload program
        dut.imem_inst.mem[0]  = 32'h00500093; // addi  x1, x0, 5
        dut.imem_inst.mem[1]  = 32'h00A08113; // addi  x2, x1, 10
        dut.imem_inst.mem[2]  = 32'h002081B3; // add   x3, x1, x2
        dut.imem_inst.mem[3]  = 32'h00302023; // sw    x3, 0(x0)
        dut.imem_inst.mem[4]  = 32'h00002203; // lw    x4, 0(x0)
        dut.imem_inst.mem[5]  = 32'h00320463; // beq   x4, x3, +8 (taken)
        dut.imem_inst.mem[6]  = 32'h3E700293; // addi  x5, x0, 999 (skipped)
        dut.imem_inst.mem[7]  = 32'h00209463; // bne   x1, x2, +8 (taken)
        dut.imem_inst.mem[8]  = 32'h37800313; // addi  x6, x0, 888 (skipped)
        dut.imem_inst.mem[9]  = 32'h123453B7; // lui   x7, 0x12345
        dut.imem_inst.mem[10] = 32'h00001417; // auipc x8, 0x1
        dut.imem_inst.mem[11] = 32'h03C00613; // addi  x12, x0, 60 (halt address)
        dut.imem_inst.mem[12] = 32'h008004EF; // jal   x9, +8
        dut.imem_inst.mem[13] = 32'h30900513; // addi  x10, x0, 777 (skipped)
        dut.imem_inst.mem[14] = 32'h000605E7; // jalr  x11, 0(x12)
        dut.imem_inst.mem[15] = 32'h0000006F; // jal   x0, 0 (halt)

        cb.rst <= 1'b0;

        // Wait 50 cb edges (pipeline needs more than single cycle did)
        ##50;

        // Arithmetic and load/store
        reg_check("addi", 5'd1, 32'd5);
        reg_check("addi", 5'd2, 32'd15);
        reg_check("add", 5'd3, 32'd20);
        mem_check("sw", 32'd0, 32'd20);
        reg_check("lw", 5'd4, 32'd20);

        // Skipped instructions never wrote their register
        reg_check("beq skip", 5'd5, 32'd0);
        reg_check("bne skip", 5'd6, 32'd0);
        reg_check("jal skip", 5'd10, 32'd0);

        // Upper immediates
        reg_check("lui", 5'd7, 32'h12345000);
        reg_check("auipc", 5'd8, 32'd4136); // pc 40 + 0x1000

        // Jumps write pc + 4
        reg_check("jal ra", 5'd9, 32'd52);
        reg_check("jalr target", 5'd12, 32'd60);
        reg_check("jalr ra", 5'd11, 32'd60);

        // Stuck on the halt loop
        assert(cb.debug_pc === 32'd60) else begin
            errors += 1;
            $error("FAIL [Final pc] Expected: [%0d] Actual: [%0d]", 32'd60, cb.debug_pc);
        end

        if (errors == 0)
            $display("PASS");
        else
            $display("FAIL: %0d errors", errors);
        $finish;
    end

endmodule
