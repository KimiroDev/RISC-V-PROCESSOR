module imm_gen(
    input  [31:0] instruction,
    output reg [31:0] imm_out
);

    wire [6:0] opcode = instruction[6:0];

    localparam I_TYPE = 7'b0010011; // ADDI, etc
    localparam LOAD   = 7'b0000011; // LW
    localparam JALR   = 7'b1100111;

    localparam S_TYPE = 7'b0100011; // SW

    localparam B_TYPE = 7'b1100011; // BEQ

    localparam U_LUI  = 7'b0110111; // LUI
    localparam U_AUIPC= 7'b0010111; // AUIPC

    localparam J_TYPE = 7'b1101111; // JAL

    always @(*) begin
        case (opcode)

            // I-Type (12-bit signed immediate)
            I_TYPE, LOAD, JALR:
                imm_out = {{20{instruction[31]}}, instruction[31:20]};

            // S-Type
            S_TYPE:
                imm_out = {{20{instruction[31]}}, instruction[31:25], instruction[11:7]};

            // B-Type (branch, shifted left 1)
            B_TYPE:
                imm_out = {{19{instruction[31]}},
                           instruction[31],
                           instruction[7],
                           instruction[30:25],
                           instruction[11:8],
                           1'b0};

            // U-Type (upper 20 bits)
            U_LUI, U_AUIPC:
                imm_out = {instruction[31:12], 12'b0};

            // J-Type (jump, shifted left 1)
            J_TYPE:
                imm_out = {{11{instruction[31]}},
                           instruction[31],
                           instruction[19:12],
                           instruction[20],
                           instruction[30:21],
                           1'b0};

            default:
                imm_out = 32'b0;

        endcase
    end

endmodule