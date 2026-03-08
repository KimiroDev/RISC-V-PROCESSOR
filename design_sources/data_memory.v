module data_memory(
    input         clk,
    input         mem_read,
    input         mem_write,
    input  [2:0]  funct3,
    input  [31:0] addr,
    input  [31:0] write_data,
    output reg [31:0] read_data
);
    reg [7:0] mem [0:4095];  // 4KB, byte addressed

    // Synchronous write
    always @(posedge clk) begin
        if (mem_write) begin
            case (funct3)
                3'b000: begin  // SB
                    mem[addr] <= write_data[7:0];
                end
                3'b001: begin  // SH
                    mem[addr]   <= write_data[7:0];
                    mem[addr+1] <= write_data[15:8];
                end
                3'b010: begin  // SW
                    mem[addr]   <= write_data[7:0];
                    mem[addr+1] <= write_data[15:8];
                    mem[addr+2] <= write_data[23:16];
                    mem[addr+3] <= write_data[31:24];
                end
            endcase
        end
    end

    // Asynchronous read
    always @(*) begin
        if (mem_read) begin
            case (funct3)
                3'b000: read_data = {{24{mem[addr][7]}},   mem[addr]};           // LB  (sign extend)
                3'b001: read_data = {{16{mem[addr+1][7]}}, mem[addr+1], mem[addr]};  // LH  (sign extend)
                3'b010: read_data = {mem[addr+3], mem[addr+2], mem[addr+1], mem[addr]}; // LW
                3'b100: read_data = {24'b0, mem[addr]};                          // LBU (zero extend)
                3'b101: read_data = {16'b0, mem[addr+1], mem[addr]};             // LHU (zero extend)
                default: read_data = 32'b0;
            endcase
        end else begin
            read_data = 32'b0;
        end
    end

endmodule