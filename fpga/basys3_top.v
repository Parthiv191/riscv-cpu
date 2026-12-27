`timescale 1ns / 1ps
`default_nettype none


// Board-level top for Basys 3: connects board pins to the CPU.
// Port names match Digilent's Basys-3-Master.xdc.
module basys3_top (
    input wire clk,   // 100 MHz board clock (pin W5)
    input wire btnR,  // right button = reset (pressed = 1)
    output wire [15:0] led    // low 16 bits of a0 (x10)
);
    wire [15:0] reg_out;

    riscv_top #(.MEMFILE("t01_addi.mem")) cpu (
        .clk        (clk),
        .rst        (btnR),
        .debug_pc   (),       // left unconnected: not used on the board
        .debug_instr(),
        .reg_out    (reg_out)
    );

    assign led = reg_out[15:0];

endmodule

`default_nettype wire
