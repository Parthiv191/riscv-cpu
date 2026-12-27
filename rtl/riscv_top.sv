`timescale 1ns/1ps
// 5-stage pipelined RISC-V: fetch, decode, execute, memory, writeback

module riscv_top #(parameter [8*32-1:0] MEMFILE = "program.mem") (
    input logic clk,
    input logic rst,
    output logic [31:0] debug_pc, // last instruction to finish writeback
    output logic [31:0] debug_instr
);

    // Pipeline registers
    // valid = 0 means bubble
    typedef struct packed {
        logic valid;
        logic [31:0] pc;
        logic [31:0] instr;
    } id_t;

    typedef struct packed {
        logic valid;
        logic [31:0] pc;
        logic [31:0] instr;
        logic reg_write;
        logic mem_write;
        logic [1:0] result_src;
        logic alu_src_a;
        logic alu_src_b;
        logic [3:0] alu_op;
        logic mul_div;
        logic [1:0] pc_src;
        logic [2:0] funct3;
        logic [31:0] rs1_data;
        logic [31:0] rs2_data;
        logic [31:0] imm;
        logic [4:0] rs1;
        logic [4:0] rs2;
        logic [4:0] rd;
    } ex_t;

    typedef struct packed {
        logic valid;
        logic [31:0] pc;
        logic [31:0] instr;
        logic reg_write;
        logic mem_write;
        logic [1:0] result_src;
        logic [31:0] alu_result;
        logic [31:0] write_data;
        logic [4:0] rd;
    } mem_t;

    typedef struct packed {
        logic valid;
        logic [31:0] pc;
        logic [31:0] instr;
        logic reg_write;
        logic [1:0] result_src;
        logic [31:0] alu_result;
        logic [31:0] read_data;
        logic [4:0] rd;
    } wb_t;

    id_t id;
    ex_t ex;
    mem_t mem;
    wb_t wb;

    // Hazard signals
    logic stall_f;
    logic stall_d;
    logic flush_d;
    logic flush_e;
    logic [1:0] forward_a_e;
    logic [1:0] forward_b_e;

    // Fetch
    logic [31:0] pc_f;
    logic [31:0] pc_next_f;
    logic [31:0] instr_f;

    // Decode
    logic [4:0] rs1_d;
    logic [4:0] rs2_d;
    logic [31:0] rf_rs1;
    logic [31:0] rf_rs2;
    logic [31:0] rs1_data_d;
    logic [31:0] rs2_data_d;
    logic [31:0] imm_d;
    logic reg_write_d;
    logic mem_write_d;
    logic [1:0] result_src_d;
    logic alu_src_a_d;
    logic alu_src_b_d;
    logic [3:0] alu_op_d;
    logic [2:0] imm_src_d;
    logic [1:0] pc_src_d;
    logic mul_div_d;

    // Execute
    logic [31:0] src_a_e;
    logic [31:0] write_data_e;
    logic [31:0] alu_a_e;
    logic [31:0] alu_b_e;
    logic [31:0] alu_result_e;
    logic [31:0] md_result_e;
    logic [31:0] ex_result_e;
    logic zero_e;
    logic branch_cond_e;
    logic pc_taken_e;
    logic [31:0] pc_target_e;

    // Memory
    logic [31:0] read_data_m;

    // Writeback
    logic [31:0] result_w;

    // Fetch 

    assign pc_next_f = pc_taken_e ? pc_target_e : pc_f + 32'd4;

    always_ff @(posedge clk) begin
        if (rst)
            pc_f <= 32'b0;
        else if (!stall_f)
            pc_f <= pc_next_f;
    end

    imem #(.MEMFILE(MEMFILE)) imem_inst (
        .addr(pc_f),
        .instr(instr_f)
    );

    // IF/ID
    always_ff @(posedge clk) begin
        if (rst || flush_d)
            id <= '0;
        else if (!stall_d) begin
            id.valid <= 1'b1;
            id.pc <= pc_f;
            id.instr <= instr_f;
        end
    end

    // Decode

    assign rs1_d = id.instr[19:15];
    assign rs2_d = id.instr[24:20];

    control control_inst (
        .opcode(id.instr[6:0]),
        .funct3(id.instr[14:12]),
        .funct7(id.instr[31:25]),
        .reg_write(reg_write_d),
        .mem_write(mem_write_d),
        .result_src(result_src_d),
        .alu_src_a(alu_src_a_d),
        .alu_src_b(alu_src_b_d),
        .alu_op(alu_op_d),
        .imm_src(imm_src_d),
        .pc_src(pc_src_d),
        .mul_div(mul_div_d)
    );

    regfile regfile_inst (
        .clk(clk),
        .we(wb.reg_write),
        .rs1_addr(rs1_d),
        .rs2_addr(rs2_d),
        .rd_addr(wb.rd),
        .rd_data(result_w),
        .rs1_data(rf_rs1),
        .rs2_data(rf_rs2)
    );

    imm_gen imm_gen_inst (
        .instr(id.instr),
        .imm_src(imm_src_d),
        .imm(imm_d)
    );

    // Regfile only updates on the clock edge, so a register being written back this cycle
    // would be read stale here. Grab it straight from writeback instead.
    assign rs1_data_d = (wb.reg_write && wb.rd != 5'd0 && wb.rd == rs1_d) ? result_w : rf_rs1;
    assign rs2_data_d = (wb.reg_write && wb.rd != 5'd0 && wb.rd == rs2_d) ? result_w : rf_rs2;

    // ID/EX
    always_ff @(posedge clk) begin
        if (rst || flush_e)
            ex <= '0;
        else begin
            ex.valid <= id.valid;
            ex.pc <= id.pc;
            ex.instr <= id.instr;
            ex.reg_write <= reg_write_d;
            ex.mem_write <= mem_write_d;
            ex.result_src <= result_src_d;
            ex.alu_src_a <= alu_src_a_d;
            ex.alu_src_b <= alu_src_b_d;
            ex.alu_op <= alu_op_d;
            ex.mul_div <= mul_div_d;
            ex.pc_src <= pc_src_d;
            ex.funct3 <= id.instr[14:12];
            ex.rs1_data <= rs1_data_d;
            ex.rs2_data <= rs2_data_d;
            ex.imm <= imm_d;
            ex.rs1 <= rs1_d;
            ex.rs2 <= rs2_d;
            ex.rd <= id.instr[11:7];
        end
    end

    // Execute

    always_comb begin
        case (forward_a_e)
            2'b01: src_a_e = result_w;
            2'b10: src_a_e = mem.alu_result;
            default: src_a_e = ex.rs1_data;
        endcase

        case (forward_b_e)
            2'b01: write_data_e = result_w;
            2'b10: write_data_e = mem.alu_result;
            default: write_data_e = ex.rs2_data;
        endcase
    end

    assign alu_a_e = ex.alu_src_a ? ex.pc : src_a_e;
    assign alu_b_e = ex.alu_src_b ? ex.imm : write_data_e;

    alu alu_inst (
        .a(alu_a_e),
        .b(alu_b_e),
        .alu_op(ex.alu_op),
        .result(alu_result_e),
        .zero(zero_e)
    );

    muldiv muldiv_inst (
        .a(src_a_e),
        .b(write_data_e),
        .funct3(ex.funct3),
        .result(md_result_e)
    );

    assign ex_result_e = ex.mul_div ? md_result_e : alu_result_e;

    // funct3[2] picks the compare (eq vs lt), funct3[0] flips it (beq->bne, blt->bge)
    always_comb begin
        branch_cond_e = ex.funct3[2] ? ~zero_e : zero_e;
        if (ex.funct3[0])
            branch_cond_e = ~branch_cond_e;
    end

    assign pc_taken_e = (ex.pc_src == 2'b01 && branch_cond_e) || ex.pc_src[1];
    assign pc_target_e = (ex.pc_src == 2'b11) ? (alu_result_e & ~32'b1) : ex.pc + ex.imm;

    // EX/MEM
    always_ff @(posedge clk) begin
        if (rst)
            mem <= '0;
        else begin
            mem.valid <= ex.valid;
            mem.pc <= ex.pc;
            mem.instr <= ex.instr;
            mem.reg_write <= ex.reg_write;
            mem.mem_write <= ex.mem_write;
            mem.result_src <= ex.result_src;
            mem.alu_result <= ex_result_e;
            mem.write_data <= write_data_e;
            mem.rd <= ex.rd;
        end
    end

    // Memory

    dmem dmem_inst (
        .clk(clk),
        .we(mem.mem_write),
        .addr(mem.alu_result),
        .wdata(mem.write_data),
        .rdata(read_data_m)
    );

    // MEM/WB
    always_ff @(posedge clk) begin
        if (rst)
            wb <= '0;
        else begin
            wb.valid <= mem.valid;
            wb.pc <= mem.pc;
            wb.instr <= mem.instr;
            wb.reg_write <= mem.reg_write;
            wb.result_src <= mem.result_src;
            wb.alu_result <= mem.alu_result;
            wb.read_data <= read_data_m;
            wb.rd <= mem.rd;
        end
    end

    // Writeback

    always_comb begin
        case (wb.result_src)
            2'b01: result_w = wb.read_data;
            2'b10: result_w = wb.pc + 32'd4;
            default: result_w = wb.alu_result;
        endcase
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            debug_pc <= 32'b0;
            debug_instr <= 32'b0;
        end
        else if (wb.valid) begin
            debug_pc <= wb.pc;
            debug_instr <= wb.instr;
        end
    end

    // Hazards

    hazard hazard_inst (
        .rs1_d(rs1_d),
        .rs2_d(rs2_d),
        .rs1_e(ex.rs1),
        .rs2_e(ex.rs2),
        .rd_e(ex.rd),
        .rd_m(mem.rd),
        .rd_w(wb.rd),
        .reg_write_m(mem.reg_write),
        .reg_write_w(wb.reg_write),
        .load_e(ex.result_src == 2'b01),
        .pc_taken_e(pc_taken_e),
        .forward_a_e(forward_a_e),
        .forward_b_e(forward_b_e),
        .stall_f(stall_f),
        .stall_d(stall_d),
        .flush_d(flush_d),
        .flush_e(flush_e)
    );

endmodule
