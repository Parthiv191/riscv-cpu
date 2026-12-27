`timescale 1ns/1ps
// Instruction memory, 64KB, word access only

module imem #(parameter [8*32-1:0] MEMFILE = "program.mem") (
    input logic [31:0] addr, // only addr[15:2] is used
    output logic [31:0] instr
);

    logic [31:0] mem [16383:0];

    initial $readmemh(MEMFILE, mem);

    assign instr = mem[addr[15:2]];

endmodule
