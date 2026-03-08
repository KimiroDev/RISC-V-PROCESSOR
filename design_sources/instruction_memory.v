
module memory(
    input clk,
    input reset,
    
    input[31:0] addr,
    output[31:0] instruction
);

    reg[7:0] mem[0:1024 * 4 - 1];
    reg[31:0] output_instruction;

    string memfile;
    
    // "C:/Users/matei/OneDrive/Desktop/Vivado/LPIC/LPIC.srcs/sources_1/new/program1.mem"
    initial begin
        if (!$value$plusargs("MEMFILE=%s", memfile)) begin
            $stop;
        end
        $display("Loading memory file: %s", memfile);

        $readmemb(memfile, mem);
        
    end
    
    
    
    assign instruction = output_instruction;

    always @(posedge clk)
        if (reset == 0) begin
            output_instruction = 0;
        end
        else output_instruction = {mem[addr + 3], mem[addr + 2], mem[addr + 1], mem[addr + 0]};

endmodule