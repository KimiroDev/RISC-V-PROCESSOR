`timescale 1ns/1ps

module top();

    reg clk, reset;
    dut dut_(.clk(clk), .reset(reset));
    
    initial begin
    
        clk = 0;
        reset = 0; // reset activ pe 0
        
        #21 reset = 1;
        #1289 $finish(312);
        
    end
    
    initial forever #5 clk = ~clk;
    
endmodule