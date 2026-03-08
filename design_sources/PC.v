

module PC(
    input clk,
    input reset,
    input[31:0] in_addr,
    
    output[31:0] out_addr
);

    reg[31:0] pc_addr;
    
    always @(posedge clk)
        if (reset == 0)
            pc_addr = 0;
        else
            pc_addr = in_addr;
    
    assign out_addr = pc_addr;

endmodule