`timescale 1ns/1ps

module tb_dmem;

    logic clk;
    initial clk = 1'b0;
    always #5 clk = ~clk;

    logic we;
    logic [31:0] addr;
    logic [31:0] wdata;
    logic [31:0] rdata;

    dmem dut(.*);

    clocking cb @(posedge clk);
        default input #1step output #1;
        /* verilator lint_off UNUSEDSIGNAL */
        /* verilator lint_off UNDRIVEN */
        output we, addr, wdata;
        input  rdata;
        /* verilator lint_on UNDRIVEN */
        /* verilator lint_on UNUSEDSIGNAL */
    endclocking

    int errors = 0;

    task automatic read_check(
        input string name,
        input [31:0] addr_in,
        input [31:0] data_exp
    );

        logic [31:0] data_out;

        @(cb);
        cb.addr <= addr_in;
        @(cb);
        data_out = cb.rdata;

        assert(data_exp === data_out) else begin
            errors += 1;
            $error("FAIL [%0s] Expected: [%08h] Actual: [%08h]", name, data_exp, data_out);
        end
    endtask

    task automatic write(
        input [31:0] addr_in,
        input [31:0] data_in
    );

        @(cb);
        cb.addr <= addr_in;
        cb.wdata <= data_in;
        cb.we <= 1'b1;
        @(cb);
        cb.we <= 1'b0;
    endtask

    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, tb_dmem);

        @(cb);
        cb.we <= 1'b0;
        cb.addr <= 32'b0;
        cb.wdata <= 32'b0;

        // Read with no write (should read 32'b0)
        read_check("Read no write", 32'h0, 32'h0);

        // Write and read right after
        write(32'h4, 32'hFFFFFFFF);
        read_check("Write then read", 32'h4, 32'hFFFFFFFF);

        // Write 2 and read 2 (words are 4 bytes apart, so 0x8 and 0xC are separate words)
        write(32'h8, 32'hAAAA1111);
        write(32'hC, 32'hBBBB2222);
        read_check("Write 2 read 2: p1", 32'h8, 32'hAAAA1111);
        read_check("Write 2 read 2: p2", 32'hC, 32'hBBBB2222);

        // Neighbour words untouched (writes to 0x8/0xC must not leak into 0x4 or 0x10)
        read_check("Neighbour below", 32'h4, 32'hFFFFFFFF);
        read_check("Neighbour above", 32'h10, 32'h0);

        // Write with we = 0 (drive pins by hand, the write task always sets we = 1)
        @(cb);
        cb.we <= 1'b0;
        cb.addr <= 32'h4;
        cb.wdata <= 32'h0;
        @(cb);

        assert(cb.rdata === 32'hFFFFFFFF) else begin
            errors += 1;
            $error("FAIL [Write while WE low] Expected: [%08h] Actual: [%08h]", 32'hFFFFFFFF, cb.rdata);
        end

        // Word addressing
        read_check("Byte offset 1", 32'h5, 32'hFFFFFFFF);
        read_check("Byte offset 2", 32'h6, 32'hFFFFFFFF);
        read_check("Byte offset 3", 32'h7, 32'hFFFFFFFF);

        // Unaligned write
        write(32'h9, 32'hCCCC3333);
        read_check("Unaligned write", 32'h8, 32'hCCCC3333);

        // Address wrap-around (only addr[15:2] is used, so 0x10008 is 0x8)
        read_check("Alias read", 32'h10008, 32'hCCCC3333);
        write(32'h1000C, 32'hDDDD4444);
        read_check("Alias write", 32'hC, 32'hDDDD4444);

        // Last address
        write(32'hFFFC, 32'h12345678);
        read_check("Last word", 32'hFFFC, 32'h12345678);
        read_check("Last word alias", 32'h1FFFC, 32'h12345678);
        
        if (errors == 0) 
            $display("PASS");
        else 
            $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule

