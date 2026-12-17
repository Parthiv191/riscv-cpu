`timescale 1ns/1ps

module tb_control;

    typedef struct packed {
        logic       reg_write;
        logic       mem_write;
        logic [1:0] result_src;
        logic       alu_src_a;
        logic       alu_src_b;
        logic [3:0] alu_op;
        logic [2:0] imm_src;
        logic [1:0] pc_src;
    } ctrl_t;

    logic  [6:0] opcode; // instr[6:0]
    logic  [2:0] funct3; // instr[14:12]
    logic  [6:0] funct7; // instr[31:25]
    logic        alu_zero; // for branch resolution
    logic       reg_write;
    logic       mem_write;
    logic [1:0] result_src; // WB mux select: 00=ALU, 01=MEM, 10=PC+4
    logic       alu_src_a; // ALU port A mux: 0=rs1, 1=pc  (for AUIPC)
    logic       alu_src_b; // ALU port B mux: 0=rs2, 1=imm
    logic [3:0] alu_op;
    logic [2:0] imm_src; // 000=I-type, 001=S-type, 010=B-type, 011=U-type, 100=J-type
    logic [1:0] pc_src; // PC mux: 0=pc+4, 1=branch, 2=jal, 3=jalr

    control dut(.*);

    // Error tracking
    int errors = 0;

    task automatic run_test(
        input string name,
        input [6:0] op_in,
        input [2:0] f3_in,
        input [6:0] f7_in,
        input az_in,
        input ctrl_t exp
    );
        ctrl_t actual;

        opcode = op_in;
        funct3 = f3_in;
        funct7 = f7_in;
        alu_zero = az_in;
        #1;

        actual = '{
            reg_write:  reg_write,
            mem_write:  mem_write,
            result_src: result_src,
            alu_src_a:  alu_src_a,
            alu_src_b:  alu_src_b,
            alu_op:     alu_op,
            imm_src:    imm_src,
            pc_src:     pc_src
        };

        assert (actual === exp) else begin
            errors += 1;
            $error("FAIL [%0s] controls: 0x%04h, expected 0x%04h", name, actual, exp);
        end
    endtask

    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, tb_control);

        // LOAD (lw)
        run_test("lw", 7'b0000011, 3'b010, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b01, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0000, imm_src: 3'b000, pc_src: 2'b00});

        // R-Type
        run_test("add", 7'b0110011, 3'b000, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b0000, imm_src: 3'b000, pc_src: 2'b00});
        run_test("sub", 7'b0110011, 3'b000, 7'b0100000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b1000, imm_src: 3'b000, pc_src: 2'b00});
        run_test("sra", 7'b0110011, 3'b101, 7'b0100000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b1101, imm_src: 3'b000, pc_src: 2'b00});

        // Store (sw)
        run_test("sw", 7'b0100011, 3'b010, 7'b0000000, 1'b0,
                 '{reg_write: 1'b0, mem_write: 1'b1, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0000, imm_src: 3'b001, pc_src: 2'b00});

        // Branch
        run_test("beq not equal", 7'b1100011, 3'b000, 7'b0000000, 1'b0,
                 '{reg_write: 1'b0, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b1000, imm_src: 3'b010, pc_src: 2'b00});
        run_test("beq", 7'b1100011, 3'b000, 7'b0000000, 1'b1,
                 '{reg_write: 1'b0, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b1000, imm_src: 3'b010, pc_src: 2'b01});
        run_test("bne", 7'b1100011, 3'b001, 7'b0000000, 1'b0,
                 '{reg_write: 1'b0, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b1000, imm_src: 3'b010, pc_src: 2'b01});
        run_test("blt", 7'b1100011, 3'b100, 7'b0000000, 1'b0,
                 '{reg_write: 1'b0, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b0010, imm_src: 3'b010, pc_src: 2'b01});
        run_test("bge", 7'b1100011, 3'b101, 7'b0000000, 1'b1,
                 '{reg_write: 1'b0, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b0010, imm_src: 3'b010, pc_src: 2'b01});
        run_test("bltu", 7'b1100011, 3'b110, 7'b0000000, 1'b0,
                 '{reg_write: 1'b0, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b0011, imm_src: 3'b010, pc_src: 2'b01});
        run_test("bgeu", 7'b1100011, 3'b111, 7'b0000000, 1'b1,
                 '{reg_write: 1'b0, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b0011, imm_src: 3'b010, pc_src: 2'b01});

        // AUIPC
        run_test("auipc", 7'b0010111, 3'b000, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b1,
                   alu_src_b: 1'b1, alu_op: 4'b0000, imm_src: 3'b011, pc_src: 2'b00});

        // LUI
        run_test("lui", 7'b0110111, 3'b000, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b1010, imm_src: 3'b011, pc_src: 2'b00});

        // JAL
        run_test("jal", 7'b1101111, 3'b000, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b10, alu_src_a: 1'b0,
                   alu_src_b: 1'b0, alu_op: 4'b0000, imm_src: 3'b100, pc_src: 2'b10});

        // OP-IMM
        run_test("addi (funct7 bit set on purpose)", 7'b0010011, 3'b000, 7'b0100000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0000, imm_src: 3'b000, pc_src: 2'b00});
        run_test("slli", 7'b0010011, 3'b001, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0001, imm_src: 3'b000, pc_src: 2'b00});
        run_test("slti", 7'b0010011, 3'b010, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0010, imm_src: 3'b000, pc_src: 2'b00});
        run_test("sltiu", 7'b0010011, 3'b011, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0011, imm_src: 3'b000, pc_src: 2'b00});
        run_test("xori", 7'b0010011, 3'b100, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0100, imm_src: 3'b000, pc_src: 2'b00});
        run_test("srli", 7'b0010011, 3'b101, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0101, imm_src: 3'b000, pc_src: 2'b00});
        run_test("srai", 7'b0010011, 3'b101, 7'b0100000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b1101, imm_src: 3'b000, pc_src: 2'b00});
        run_test("ori", 7'b0010011, 3'b110, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0110, imm_src: 3'b000, pc_src: 2'b00});
        run_test("andi", 7'b0010011, 3'b111, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b00, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0111, imm_src: 3'b000, pc_src: 2'b00});

        // JALR
        run_test("jalr", 7'b1100111, 3'b000, 7'b0000000, 1'b0,
                 '{reg_write: 1'b1, mem_write: 1'b0, result_src: 2'b10, alu_src_a: 1'b0,
                   alu_src_b: 1'b1, alu_op: 4'b0000, imm_src: 3'b000, pc_src: 2'b11});

        if (errors == 0) $display("PASS");
        else             $display("FAIL: %0d errors", errors);

        $finish;
    end

endmodule
