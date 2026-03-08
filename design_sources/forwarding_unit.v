module forwarding_unit(
    input  [4:0] id_ex_rs1,        // rs1 address in EX stage
    input  [4:0] id_ex_rs2,        // rs2 address in EX stage
    input  [4:0] ex_mem_rd,        // destination reg in MEM stage
    input        ex_mem_reg_write, // MEM stage writing to reg?
    input  [4:0] mem_wb_rd,        // destination reg in WB stage
    input        mem_wb_reg_write, // WB stage writing to reg?
    output reg [1:0] fwd_a,        // forwarding select for ALU input A
    output reg [1:0] fwd_b         // forwarding select for ALU input B
);
    // fwd encoding: 00=no forward (use ID/EX), 10=forward from EX/MEM, 01=forward from MEM/WB

    always @(*) begin
        // Default: no forwarding
        fwd_a = 2'b00;
        fwd_b = 2'b00;

        // EX/MEM forwarding (higher priority — more recent result)
        if (ex_mem_reg_write && (ex_mem_rd != 5'b0) && (ex_mem_rd == id_ex_rs1))
            fwd_a = 2'b10;
        if (ex_mem_reg_write && (ex_mem_rd != 5'b0) && (ex_mem_rd == id_ex_rs2))
            fwd_b = 2'b10;

        // MEM/WB forwarding (lower priority — only if EX/MEM didn't already forward)
        if (mem_wb_reg_write && (mem_wb_rd != 5'b0) && (mem_wb_rd == id_ex_rs1)
            && !(ex_mem_reg_write && (ex_mem_rd != 5'b0) && (ex_mem_rd == id_ex_rs1)))
            fwd_a = 2'b01;
        if (mem_wb_reg_write && (mem_wb_rd != 5'b0) && (mem_wb_rd == id_ex_rs2)
            && !(ex_mem_reg_write && (ex_mem_rd != 5'b0) && (ex_mem_rd == id_ex_rs2)))
            fwd_b = 2'b01;
    end

endmodule
