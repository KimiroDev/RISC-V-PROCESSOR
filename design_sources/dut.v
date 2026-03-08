`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: dut
//////////////////////////////////////////////////////////////////////////////////

module dut(
    input clk,
    input reset
    );

    // INSTRUCTION FETCH ---------------------------------------------------------
    wire [31:0] pc_addr;
    wire [31:0] mux_to_pc;
    PC pc(.clk(clk), .in_addr(mux_to_pc), .out_addr(pc_addr), .reset(reset));

    wire [31:0] output_reg_1;
    wire [31:0] output_reg_2;
    wire [4:0]  read_reg_1;
    wire [4:0]  read_reg_2;
    reg         regwrite;
    reg  [4:0]  write_reg;
    reg  [31:0] write_data;
    wire [31:0] instruction_fetch;
    memory Instr_Mem(.clk(clk), .reset(reset), .addr(pc_addr), .instruction(instruction_fetch));

    // Hazard wires declared early — used in IF/ID latch below
    wire if_id_stall;
    wire id_ex_flush;

    // IF/ID pipeline register ---------------------------------------------------
    reg [31:0] if_id_pc_addr;
    reg [31:0] if_id_instruction;
    wire pipeline_flush;

    always @(posedge clk or negedge reset) begin
    if (!reset || pipeline_flush) begin
        if_id_pc_addr     <= 0;
        if_id_instruction <= 0;
    end else if (!if_id_stall) begin
        if_id_pc_addr     <= pc_addr;
        if_id_instruction <= instruction_fetch;
    end
end

    // INSTRUCTION DECODE --------------------------------------------------------
    wire [6:0]  opcode_ctrl;
    assign opcode_ctrl = if_id_instruction[6:0];

    wire        ts_branch;
    wire        ts_jump;
    wire        ts_mem_read;
    wire [1:0]  ts_mem_to_reg;
    wire [1:0]  ts_alu_op;
    wire        ts_mem_write;
    wire [1:0]  id_alu_src_a;
    wire [1:0]  id_alu_src_b;
    wire        ts_reg_write;
    wire [2:0]  id_imm_src;
    wire [31:0] id_immediate_value;

    control Control (
        .opcode     (opcode_ctrl),
        .branch     (ts_branch),
        .jump       (ts_jump),
        .mem_read   (ts_mem_read),
        .mem_to_reg (ts_mem_to_reg),
        .alu_op     (ts_alu_op),
        .mem_write  (ts_mem_write),
        .alu_src_a  (id_alu_src_a),
        .alu_src_b  (id_alu_src_b),
        .reg_write  (ts_reg_write),
        .imm_src    (id_imm_src)
    );

    assign read_reg_1 = if_id_instruction[19:15]; // rs1
    assign read_reg_2 = if_id_instruction[24:20]; // rs2

    register_bank Register_bank(
        .clk(clk), .reset(reset),
        .read_reg_1(read_reg_1), .read_reg_2(read_reg_2),
        .output_reg_1(output_reg_1), .output_reg_2(output_reg_2),
        .write_reg(write_reg), .write_data(write_data), .regwrite(regwrite)
    );

    imm_gen Imm_gen(.instruction(if_id_instruction), .imm_out(id_immediate_value));

    // ID/EX pipeline registers --------------------------------------------------
    reg [31:0] id_ex_rs1;
    reg [31:0] id_ex_rs2;
    reg [31:0] id_ex_imm;
    reg [31:0] id_ex_pc;
    reg [31:0] id_ex_pc_plus4;
    reg [4:0]  id_ex_rd;
    reg [4:0]  id_ex_rs1_addr;  // for forwarding unit
    reg [4:0]  id_ex_rs2_addr;  // for forwarding unit
    reg [2:0]  id_ex_funct3;
    reg [6:0]  id_ex_funct7;
    reg [1:0]  id_ex_alu_src_a;
    reg [1:0]  id_ex_alu_src_b;
    reg [1:0]  id_ex_alu_op;
    reg        id_ex_reg_write;
    reg [1:0]  id_ex_mem_to_reg;
    reg        id_ex_mem_read;
    reg        id_ex_mem_write;
    reg        id_ex_branch;
    reg        id_ex_jump;

    // HAZARD DETECTION ----------------------------------------------------------
    hazard_detection Hazard_Detection(
        .id_ex_mem_read  (id_ex_mem_read),
        .id_ex_rd        (id_ex_rd),
        .if_id_rs1       (if_id_instruction[19:15]),
        .if_id_rs2       (if_id_instruction[24:20]),
        .stall           (if_id_stall),
        .flush           (id_ex_flush)
    );

    always @(posedge clk or negedge reset) begin
        if (!reset || id_ex_flush || pipeline_flush) begin                  // async active-low reset
            id_ex_rs1        <= 0;
            id_ex_rs2        <= 0;
            id_ex_imm        <= 0;
            id_ex_pc         <= 0;
            id_ex_pc_plus4   <= 0;
            id_ex_rd         <= 0;
            id_ex_rs1_addr   <= 0;
            id_ex_rs2_addr   <= 0;
            id_ex_funct3     <= 0;
            id_ex_funct7     <= 0;
            id_ex_alu_src_a  <= 0;
            id_ex_alu_src_b  <= 0;
            id_ex_alu_op     <= 0;
            id_ex_reg_write  <= 0;
            id_ex_mem_to_reg <= 0;
            id_ex_mem_read   <= 0;
            id_ex_mem_write  <= 0;
            id_ex_branch     <= 0;
            id_ex_jump       <= 0;
        end else begin
            id_ex_rs1        <= output_reg_1;
            id_ex_rs2        <= output_reg_2;
            id_ex_imm        <= id_immediate_value;
            id_ex_pc         <= if_id_pc_addr;
            id_ex_pc_plus4   <= if_id_pc_addr + 4;
            id_ex_rd         <= if_id_instruction[11:7];
            id_ex_rs1_addr   <= if_id_instruction[19:15];
            id_ex_rs2_addr   <= if_id_instruction[24:20];
            id_ex_funct3     <= if_id_instruction[14:12];
            id_ex_funct7     <= if_id_instruction[31:25];
            id_ex_alu_src_a  <= id_alu_src_a;
            id_ex_alu_src_b  <= id_alu_src_b;
            id_ex_alu_op     <= ts_alu_op;
            id_ex_reg_write  <= ts_reg_write;
            id_ex_mem_to_reg <= ts_mem_to_reg;
            id_ex_mem_read   <= ts_mem_read;
            id_ex_mem_write  <= ts_mem_write;
            id_ex_branch     <= ts_branch;
            id_ex_jump       <= ts_jump;
        end
    end

    // INSTRUCTION EXECUTE -------------------------------------------------------
    // Forward declarations — these regs are declared later but referenced in forwarding muxes
    reg        ex_mem_reg_write;
    reg [31:0] ex_mem_alu_result;
    reg [4:0]  ex_mem_rd;
    reg        mem_wb_reg_write;
    reg [4:0]  mem_wb_rd;
    wire [31:0] wb_write_data;

    wire [31:0] ex_alu_result;
    wire        ex_alu_zero;
    wire [31:0] ex_alu_inp_a;
    wire [31:0] ex_alu_inp_b;
    wire [31:0] ex_branch_target;
    wire [3:0]  ex_alu_ctrl;

    // FORWARDING ----------------------------------------------------------------
    wire [1:0] fwd_a;
    wire [1:0] fwd_b;

    forwarding_unit Forwarding_Unit(
        .id_ex_rs1        (id_ex_rs1_addr),
        .id_ex_rs2        (id_ex_rs2_addr),
        .ex_mem_rd        (ex_mem_rd),
        .ex_mem_reg_write (ex_mem_reg_write),
        .mem_wb_rd        (mem_wb_rd),
        .mem_wb_reg_write (mem_wb_reg_write),
        .fwd_a            (fwd_a),
        .fwd_b            (fwd_b)
    );

    // Forwarding muxes — select correct RS1/RS2 source
    wire [31:0] ex_rs1_fwd;
    wire [31:0] ex_rs2_fwd;

    assign ex_rs1_fwd = (fwd_a == 2'b10) ? ex_mem_alu_result :  // forward from EX/MEM
                        (fwd_a == 2'b01) ? wb_write_data      :  // forward from MEM/WB
                                           id_ex_rs1;            // no forwarding

    assign ex_rs2_fwd = (fwd_b == 2'b10) ? ex_mem_alu_result :  // forward from EX/MEM
                        (fwd_b == 2'b01) ? wb_write_data      :  // forward from MEM/WB
                                           id_ex_rs2;            // no forwarding

    // ALU source muxes operate on forwarded values
    assign ex_alu_inp_a = (id_ex_alu_src_a == 2'b00) ? ex_rs1_fwd :
                          (id_ex_alu_src_a == 2'b01) ? id_ex_pc   :
                                                        32'b0;

    assign ex_alu_inp_b = (id_ex_alu_src_b == 2'b00) ? ex_rs2_fwd :
                          (id_ex_alu_src_b == 2'b01) ? id_ex_imm  :
                                                        32'd4;

    assign ex_branch_target = id_ex_pc + id_ex_imm;

    alu_control ALU_Control(
        .alu_op   (id_ex_alu_op),
        .funct3   (id_ex_funct3),
        .funct7   (id_ex_funct7),
        .alu_ctrl (ex_alu_ctrl)
    );

    wire ex_alu_lt;
    wire ex_alu_ltu;

    alu ALU (
        .a        (ex_alu_inp_a),
        .b        (ex_alu_inp_b),
        .alu_ctrl (ex_alu_ctrl),
        .result   (ex_alu_result),
        .zero     (ex_alu_zero),
        .lt       (ex_alu_lt),    // add
        .ltu      (ex_alu_ltu)    // add
    );

    // EX/MEM pipeline registers -------------------------------------------------
    reg [1:0]  ex_mem_mem_to_reg;
    reg        ex_mem_mem_read;
    reg        ex_mem_mem_write;
    reg        ex_mem_branch;
    reg        ex_mem_jump;
    reg [31:0] ex_mem_rs2_data;
    reg [31:0] ex_mem_pc_plus4;
    reg [31:0] ex_mem_branch_target;
    reg        ex_mem_zero;
    reg [2:0]  ex_mem_funct3;
    
    reg ex_mem_lt;
    reg ex_mem_ltu;

    always @(posedge clk or negedge reset) begin
        if (!reset) begin
            ex_mem_reg_write      <= 0;
            ex_mem_mem_to_reg     <= 0;
            ex_mem_mem_read       <= 0;
            ex_mem_mem_write      <= 0;
            ex_mem_branch         <= 0;
            ex_mem_jump           <= 0;
            ex_mem_alu_result     <= 0;
            ex_mem_rs2_data       <= 0;
            ex_mem_pc_plus4       <= 0;
            ex_mem_branch_target  <= 0;
            ex_mem_zero           <= 0;
            ex_mem_rd             <= 0;
            ex_mem_funct3         <= 0;
            ex_mem_lt  <= 0;
            ex_mem_ltu <= 0;
        end else begin
            ex_mem_reg_write      <= id_ex_reg_write;
            ex_mem_mem_to_reg     <= id_ex_mem_to_reg;
            ex_mem_mem_read       <= id_ex_mem_read;
            ex_mem_mem_write      <= id_ex_mem_write;
            ex_mem_branch         <= id_ex_branch;
            ex_mem_jump           <= id_ex_jump;
            ex_mem_alu_result     <= ex_alu_result;
            ex_mem_rs2_data       <= ex_rs2_fwd;   // forwarded rs2 for stores
            ex_mem_pc_plus4       <= id_ex_pc_plus4;
            ex_mem_branch_target  <= ex_branch_target;
            ex_mem_zero           <= ex_alu_zero;
            ex_mem_rd             <= id_ex_rd;
            ex_mem_funct3         <= id_ex_funct3;
            ex_mem_lt             <= ex_alu_lt;
            ex_mem_ltu            <= ex_alu_ltu;
        end
    end

    // MEMORY --------------------------------------------------------------------
    wire [31:0] mem_read_data;

    wire        branch_taken;
    assign branch_taken = ex_mem_branch & (
    (ex_mem_funct3 == 3'b000) ?  ex_mem_zero :   // BEQ
    (ex_mem_funct3 == 3'b001) ? ~ex_mem_zero :   // BNE
    (ex_mem_funct3 == 3'b100) ?  ex_mem_lt   :   // BLT
    (ex_mem_funct3 == 3'b101) ? ~ex_mem_lt   :   // BGE
    (ex_mem_funct3 == 3'b110) ?  ex_mem_ltu  :   // BLTU
    (ex_mem_funct3 == 3'b111) ? ~ex_mem_ltu  :   // BGEU
    1'b0
);
    assign mux_to_pc = ex_mem_jump  ? ex_mem_alu_result    :
                       branch_taken ? ex_mem_branch_target :
                                      pc_addr + 4;

    data_memory Data_Mem(
        .clk        (clk),
        .mem_read   (ex_mem_mem_read),
        .mem_write  (ex_mem_mem_write),
        .funct3     (ex_mem_funct3),
        .addr       (ex_mem_alu_result),
        .write_data (ex_mem_rs2_data),
        .read_data  (mem_read_data)
    );

    // MEM/WB pipeline registers -------------------------------------------------
    reg [31:0] mem_wb_alu_result;
    reg [31:0] mem_wb_read_data;
    reg [31:0] mem_wb_pc_plus4;
    reg [1:0]  mem_wb_mem_to_reg;

    always @(posedge clk or negedge reset) begin
        if (!reset) begin
            mem_wb_alu_result <= 0;
            mem_wb_read_data  <= 0;
            mem_wb_pc_plus4   <= 0;
            mem_wb_rd         <= 0;
            mem_wb_reg_write  <= 0;
            mem_wb_mem_to_reg <= 0;
        end else begin
            mem_wb_alu_result <= ex_mem_alu_result;
            mem_wb_read_data  <= mem_read_data;
            mem_wb_pc_plus4   <= ex_mem_pc_plus4;
            mem_wb_rd         <= ex_mem_rd;
            mem_wb_reg_write  <= ex_mem_reg_write;
            mem_wb_mem_to_reg <= ex_mem_mem_to_reg;
        end
    end

    // WRITEBACK -----------------------------------------------------------------
    assign wb_write_data = (mem_wb_mem_to_reg == 2'b00) ? mem_wb_alu_result :
                           (mem_wb_mem_to_reg == 2'b01) ? mem_wb_read_data  :
                                                          mem_wb_pc_plus4;

    always @(*) begin
        write_reg  = mem_wb_rd;
        write_data = wb_write_data;
        regwrite   = mem_wb_reg_write;
    end

    assign pipeline_flush = branch_taken | ex_mem_jump;

endmodule