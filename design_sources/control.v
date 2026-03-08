module control(
    input  [6:0] opcode,
    output reg        branch,
    output reg        jump,
    output reg        mem_read,
    output reg [1:0]  mem_to_reg,  // 2-bit: 00=ALU result, 01=memory, 10=PC+4
    output reg [1:0]  alu_op,
    output reg        mem_write,
    output reg [1:0]  alu_src_a,   // 00=RS1, 01=PC, 10=zero (LUI)
    output reg [1:0]  alu_src_b,   // 00=RS2, 01=Imm, 10=4 (PC+4)
    output reg        reg_write,
    output reg [2:0]  imm_src      // 3-bit for all immediate encodings
);

    // alu_src_a encoding
    localparam SRCA_RS1  = 2'b00;
    localparam SRCA_PC   = 2'b01;
    localparam SRCA_ZERO = 2'b10;

    // alu_src_b encoding
    localparam SRCB_RS2  = 2'b00;
    localparam SRCB_IMM  = 2'b01;
    localparam SRCB_FOUR = 2'b10;

    // mem_to_reg encoding
    localparam WB_ALU   = 2'b00;  // write ALU result
    localparam WB_MEM   = 2'b01;  // write memory read data
    localparam WB_PC4   = 2'b10;  // write PC+4 (JAL/JALR)

    // imm_src encoding
    localparam IMM_I = 3'b000;
    localparam IMM_S = 3'b001;
    localparam IMM_B = 3'b010;
    localparam IMM_J = 3'b011;
    localparam IMM_U = 3'b100;

always @(*) begin
    // Default values
    branch     = 0;
    jump       = 0;
    mem_read   = 0;
    mem_to_reg = WB_ALU;
    alu_op     = 2'b00;
    mem_write  = 0;
    alu_src_a  = SRCA_RS1;
    alu_src_b  = SRCB_RS2;
    reg_write  = 0;
    imm_src    = IMM_I;

    case(opcode)
        7'b0110011: begin // R-type
            reg_write  = 1;
            alu_op     = 2'b10;
            mem_to_reg = WB_ALU;
        end

        7'b0010011: begin // I-type (ALU immediate)
            reg_write  = 1;
            alu_op     = 2'b10;
            alu_src_b  = SRCB_IMM;
            mem_to_reg = WB_ALU;
            imm_src    = IMM_I;
        end

        7'b0000011: begin // Load
            mem_read   = 1;
            mem_to_reg = WB_MEM;   // write data from memory
            reg_write  = 1;
            alu_src_b  = SRCB_IMM;
            imm_src    = IMM_I;
        end

        7'b0100011: begin // Store
            mem_write  = 1;
            alu_src_b  = SRCB_IMM;
            imm_src    = IMM_S;
        end

        7'b1100011: begin // Branch (B-type)
            branch     = 1;
            alu_op     = 2'b01;
            imm_src    = IMM_B;
        end

        7'b1101111: begin // JAL
            jump       = 1;
            reg_write  = 1;
            alu_src_a  = SRCA_PC;
            alu_src_b  = SRCB_IMM;
            mem_to_reg = WB_PC4;   // write PC+4 to rd
            imm_src    = IMM_J;
        end

        7'b1100111: begin // JALR
            jump       = 1;
            reg_write  = 1;
            alu_src_a  = SRCA_RS1;
            alu_src_b  = SRCB_IMM;
            mem_to_reg = WB_PC4;   // write PC+4 to rd
            imm_src    = IMM_I;
        end

        7'b0110111: begin // LUI
            reg_write  = 1;
            alu_src_a  = SRCA_ZERO;
            alu_src_b  = SRCB_IMM;
            mem_to_reg = WB_ALU;
            imm_src    = IMM_U;
        end

        7'b0010111: begin // AUIPC
            reg_write  = 1;
            alu_src_a  = SRCA_PC;
            alu_src_b  = SRCB_IMM;
            mem_to_reg = WB_ALU;
            imm_src    = IMM_U;
        end

        default: begin
            // All signals remain at defaults
        end
    endcase
end

endmodule