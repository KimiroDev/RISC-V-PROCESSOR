module hazard_detection(
    input        id_ex_mem_read,   // load instruction currently in EX?
    input  [4:0] id_ex_rd,         // destination of load in EX
    input  [4:0] if_id_rs1,        // rs1 of instruction in ID
    input  [4:0] if_id_rs2,        // rs2 of instruction in ID
    output reg   stall,            // freeze PC and IF/ID
    output reg   flush             // insert NOP bubble into ID/EX
);
    // Load-use hazard: load in EX, and ID instruction needs the result
    // Forwarding cannot help here — the data isn't available until end of MEM
    // Solution: stall for 1 cycle (freeze PC + IF/ID, flush ID/EX)

    always @(*) begin
        if (id_ex_mem_read &&
            (id_ex_rd != 5'b0) &&
            ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2)))
        begin
            stall = 1;  // freeze PC and IF/ID register
            flush = 1;  // insert bubble into ID/EX
        end else begin
            stall = 0;
            flush = 0;
        end
    end

endmodule
