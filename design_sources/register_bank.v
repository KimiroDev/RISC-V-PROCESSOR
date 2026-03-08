module register_bank (
    input clk,
    input reset,
    
    input[4:0] read_reg_1,
    input[4:0] read_reg_2,
    output[31:0] output_reg_1,
    output[31:0] output_reg_2,
    
    input[4:0] write_reg,
    input[31:0] write_data,
    input regwrite
);

    reg[31:0] registers[0:31];
    integer i;

    always @(negedge clk or posedge reset) begin
        if (reset == 0)
            for (i = 0; i < 32; i = i + 1) begin
                registers[i] = 32'b0;
            end
        else if (regwrite == 1 && write_reg != 5'b0) begin
            registers[write_reg] = write_data;
        end
    end
    
    // forward write to read if same register
    assign output_reg_1 = (regwrite && write_reg == read_reg_1 && write_reg != 0) 
                          ? write_data : registers[read_reg_1];

    assign output_reg_2 = (regwrite && write_reg == read_reg_2 && write_reg != 0)
                          ? write_data : registers[read_reg_2];
    
endmodule