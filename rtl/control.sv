`timescale 1ns/1ps
// Control unit, runs in decode

module control (
    input logic [6:0] opcode,
    input logic [2:0] funct3,
    input logic [6:0] funct7, // only funct7[5] and funct7[0] are used
    output logic reg_write,
    output logic mem_write,
    output logic [1:0] result_src, // 00=ALU, 01=MEM, 10=PC+4
    output logic alu_src_a, // 0=rs1, 1=pc
    output logic alu_src_b, // 0=rs2, 1=imm
    output logic [3:0] alu_op,
    output logic [2:0] imm_src, // 000=I, 001=S, 010=B, 011=U, 100=J
    output logic [1:0] pc_src, // 00=pc+4, 01=branch, 10=jal, 11=jalr
    output logic mul_div // RV32M, result comes from muldiv instead of the ALU
);

    always_comb begin
        reg_write = 1'b0;
        mem_write = 1'b0;
        result_src = 2'b00;
        alu_src_a = 1'b0;
        alu_src_b = 1'b0;
        alu_op = 4'b0000;
        imm_src = 3'b000;
        pc_src = 2'b00;
        mul_div = 1'b0;

        case (opcode)
            // Load (lw only)
            7'b0000011: begin
                reg_write = 1'b1;
                result_src = 2'b01;
                alu_src_b = 1'b1;
            end

            // R-type, funct7 = 0000001 is RV32M
            7'b0110011: begin
                reg_write = 1'b1;
                alu_op = {funct7[5], funct3};
                mul_div = funct7[0];
            end

            // Store (sw only)
            7'b0100011: begin
                mem_write = 1'b1;
                alu_src_b = 1'b1;
                imm_src = 3'b001;
            end

            // Branch
            // pc_src = 01 only means "this is a branch", taken or not is decided in execute
            7'b1100011: begin
                imm_src = 3'b010;
                pc_src = 2'b01;
                case (funct3[2:1])
                    2'b10: alu_op = 4'b0010; // SLT
                    2'b11: alu_op = 4'b0011; // SLTU
                    default: alu_op = 4'b1000; // SUB
                endcase
            end

            // AUIPC
            7'b0010111: begin
                reg_write = 1'b1;
                alu_src_a = 1'b1;
                alu_src_b = 1'b1;
                imm_src = 3'b011;
            end

            // LUI
            7'b0110111: begin
                reg_write = 1'b1;
                alu_src_b = 1'b1;
                alu_op = 4'b1010;
                imm_src = 3'b011;
            end

            // JAL
            7'b1101111: begin
                reg_write = 1'b1;
                result_src = 2'b10;
                imm_src = 3'b100;
                pc_src = 2'b10;
            end

            // I-type ALU
            7'b0010011: begin
                reg_write = 1'b1;
                alu_src_b = 1'b1;
                if (funct3 == 3'b101)
                    alu_op = {funct7[5], funct3};
                else
                    alu_op = {1'b0, funct3};
            end

            // JALR
            7'b1100111: begin
                reg_write = 1'b1;
                result_src = 2'b10;
                alu_src_b = 1'b1;
                pc_src = 2'b11;
            end

            default: ;
        endcase
    end

endmodule
