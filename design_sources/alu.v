module alu(
    input  [31:0] a,
    input  [31:0] b,
    input  [3:0]  alu_ctrl,
    output reg [31:0] result,
    output zero,
    output lt,    // add
    output ltu    // add
);

    assign zero = (result == 0);
    assign lt   = ($signed(a) < $signed(b));  // add
    assign ltu  = (a < b);                    // add

    localparam ALU_ADD  = 4'b0000;
    localparam ALU_SUB  = 4'b0001;
    localparam ALU_AND  = 4'b0010;
    localparam ALU_OR   = 4'b0011;
    localparam ALU_XOR  = 4'b0100;
    localparam ALU_SLT  = 4'b0101; // Set less than (signed)
    localparam ALU_SLTU = 4'b0110; // Set less than (unsigned)
    localparam ALU_SLL  = 4'b0111; // Shift left logical
    localparam ALU_SRL  = 4'b1000; // Shift right logical
    localparam ALU_SRA  = 4'b1001; // Shift right arithmetic

    always @(*) begin
        case (alu_ctrl)
            ALU_ADD: result = a + b;
            ALU_SUB: result = a - b;
            ALU_AND:  result = a & b;
            ALU_OR:   result = a | b;
            ALU_XOR:  result = a ^ b;
            ALU_SLT:  result = ($signed(a) < $signed(b)) ? 32'b1 : 32'b0;
            ALU_SLTU: result = (a < b) ? 32'b1 : 32'b0;
            ALU_SLL:  result = b << a[4:0];
            ALU_SRL:  result = b >> a[4:0];
            ALU_SRA:  result = $signed(b) >>> a[4:0];
            default:  result = 32'b0;
        endcase
    end

endmodule