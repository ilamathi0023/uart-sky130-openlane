`timescale 1ns/1ps
module tb_uart;
    reg clk = 0, rst_n = 0, tx_start = 0;
    reg [7:0] tx_data = 0;
    wire tx, tx_busy, tx_done, rx_valid;
    wire [7:0] rx_data;
    integer errors = 0;

    // Small CLKS_PER_BIT keeps the simulation fast; TX is looped back to RX
    uart_top #(.CLKS_PER_BIT(16)) dut (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start), .tx_data(tx_data),
        .tx(tx), .tx_busy(tx_busy), .tx_done(tx_done),
        .rx(tx), .rx_data(rx_data), .rx_valid(rx_valid));

    always #10 clk = ~clk;   // 50 MHz

    task send_check(input [7:0] b);
        begin
            @(posedge clk); tx_data <= b; tx_start <= 1;
            @(posedge clk); tx_start <= 0;
            wait (rx_valid);
            @(posedge clk);
            if (rx_data === b) $display("PASS: sent %h, received %h", b, rx_data);
            else begin
                $display("FAIL: sent %h, received %h", b, rx_data);
                errors = errors + 1;
            end
            wait (tx_done);
            @(posedge clk);
        end
    endtask

    initial begin
        $dumpfile("uart.vcd");
        $dumpvars(0, tb_uart);
        #100 rst_n = 1;
        repeat (5) @(posedge clk);
        send_check(8'hA5);
        send_check(8'h3C);
        send_check(8'h00);
        send_check(8'hFF);
        send_check(8'h55);
        if (errors == 0) $display("ALL TESTS PASSED");
        else $display("%0d TESTS FAILED", errors);
        $finish;
    end

    initial begin
        #2000000;
        $display("TIMEOUT");
        $finish;
    end
endmodule
