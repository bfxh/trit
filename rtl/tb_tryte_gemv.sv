`timescale 1ns / 1ps

module tb_tryte_gemv;
    parameter ROWS = 8;
    parameter COLS = 10;
    parameter GPR  = (COLS + 4) / 5;

    reg clk, rst_n, start;
    wire signed [15:0] y_data;
    wire y_we;
    wire [15:0] y_addr;
    wire done, busy;

    reg [31:0] expected [0:ROWS-1];
    integer written, errors;

    tryte_gemv #(
        .ROWS(ROWS),
        .COLS(COLS)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .y_data(y_data),
        .y_we(y_we),
        .y_addr(y_addr),
        .done(done),
        .busy(busy),
        .we_w(1'b0),
        .addr_w(32'd0),
        .din_w(8'd0),
        .we_x(1'b0),
        .addr_x(32'd0),
        .din_x(8'd0)
    );

    initial begin
        $readmemh("y.hex", expected);
    end

    always #5 clk = ~clk;

    always @(posedge clk) begin
        if (rst_n && y_we) begin
            written = written + 1;
            if ($signed(y_data) !== $signed(expected[y_addr])) begin
                errors = errors + 1;
                $display("Y MISMATCH row=%0d got=%0d exp=%0d", y_addr, $signed(y_data), $signed(expected[y_addr]));
            end
        end
    end

    initial begin
        clk = 0;
        rst_n = 0;
        start = 0;
        written = 0;
        errors = 0;

        #20 rst_n = 1;
        #10 start = 1;
        #10 start = 0;

        wait (done);
        #20;

        if (written !== ROWS) begin
            errors = errors + 1;
            $display("Y WRITE COUNT expected=%0d got=%0d", ROWS, written);
        end
        if (errors == 0) begin
            $display("TRYTE_GEMV PASS rows=%0d cols=%0d gpr=%0d cycles~=%0d", ROWS, COLS, GPR, ROWS * GPR + 2);
        end else begin
            $display("TRYTE_GEMV FAIL errors=%0d", errors);
        end
        $finish;
    end
endmodule
