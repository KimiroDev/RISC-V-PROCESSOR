module alu_control(
    input  [1:0]     alu_op,
    input  [2:0]     funct3,
    input  [6:0]     funct7,
    output reg [3:0] alu_ctrl   // widened to 4 bits to match assignments
);

    always @(*) begin
        case (alu_op)

            2'b00: alu_ctrl = 4'b0000; // loads/stores → ADD

            2'b01: alu_ctrl = 4'b0001; // branches → SUB (BEQ/BNE comparison)

            2'b10: begin // R-type and I-type arithmetic
                case (funct3)
                    3'b000: alu_ctrl = (funct7 == 7'b0100000) ? 4'b0001  // SUB
                                                               : 4'b0000; // ADD
                    3'b111: alu_ctrl = 4'b0010; // AND
                    3'b110: alu_ctrl = 4'b0011; // OR
                    3'b100: alu_ctrl = 4'b0100; // XOR
                    3'b010: alu_ctrl = 4'b0101; // SLT
                    3'b011: alu_ctrl = 4'b0110; // SLTU
                    3'b001: alu_ctrl = 4'b0111; // SLL
                    3'b101: alu_ctrl = (funct7 == 7'b0100000) ? 4'b1001  // SRA
                                                               : 4'b1000; // SRL
                    default: alu_ctrl = 4'b0000;
                endcase
            end

            default: alu_ctrl = 4'b0000;
        endcase
    end
endmodule