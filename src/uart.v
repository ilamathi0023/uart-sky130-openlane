// ---------------- UART Transmitter ----------------
module uart_tx #(parameter CLKS_PER_BIT = 434)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output reg        tx,
    output reg        tx_busy,
    output reg        tx_done
);
    localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;
    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  data_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; tx <= 1'b1; tx_busy <= 1'b0; tx_done <= 1'b0;
            clk_cnt <= 16'd0; bit_idx <= 3'd0; data_reg <= 8'd0;
        end else begin
            tx_done <= 1'b0;
            case (state)
                IDLE: begin
                    tx <= 1'b1; clk_cnt <= 16'd0; bit_idx <= 3'd0; tx_busy <= 1'b0;
                    if (tx_start) begin
                        data_reg <= tx_data; tx_busy <= 1'b1; state <= START;
                    end
                end
                START: begin
                    tx <= 1'b0;
                    if (clk_cnt == CLKS_PER_BIT-1) begin clk_cnt <= 16'd0; state <= DATA; end
                    else clk_cnt <= clk_cnt + 1'b1;
                end
                DATA: begin
                    tx <= data_reg[bit_idx];
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 16'd0;
                        if (bit_idx == 3'd7) begin bit_idx <= 3'd0; state <= STOP; end
                        else bit_idx <= bit_idx + 1'b1;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
                STOP: begin
                    tx <= 1'b1;
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 16'd0; tx_done <= 1'b1; state <= IDLE;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
            endcase
        end
    end
endmodule

// ---------------- UART Receiver ----------------
module uart_rx #(parameter CLKS_PER_BIT = 434)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_valid
);
    localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;
    reg        rx_s1, rx_s2;          // 2-flop synchronizer
    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shift;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin rx_s1 <= 1'b1; rx_s2 <= 1'b1; end
        else begin rx_s1 <= rx; rx_s2 <= rx_s1; end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; clk_cnt <= 16'd0; bit_idx <= 3'd0;
            shift <= 8'd0; rx_data <= 8'd0; rx_valid <= 1'b0;
        end else begin
            rx_valid <= 1'b0;
            case (state)
                IDLE: begin
                    clk_cnt <= 16'd0; bit_idx <= 3'd0;
                    if (!rx_s2) state <= START;
                end
                START: begin   // wait to middle of start bit
                    if (clk_cnt == (CLKS_PER_BIT-1)/2) begin
                        clk_cnt <= 16'd0;
                        if (!rx_s2) state <= DATA; else state <= IDLE;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
                DATA: begin    // sample in the middle of each bit
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 16'd0; shift[bit_idx] <= rx_s2;
                        if (bit_idx == 3'd7) begin bit_idx <= 3'd0; state <= STOP; end
                        else bit_idx <= bit_idx + 1'b1;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 16'd0; state <= IDLE;
                        if (rx_s2) begin rx_data <= shift; rx_valid <= 1'b1; end
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
            endcase
        end
    end
endmodule

// ---------------- Top Level ----------------
module uart_top #(parameter CLKS_PER_BIT = 434)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output wire       tx,
    output wire       tx_busy,
    output wire       tx_done,
    input  wire       rx,
    output wire [7:0] rx_data,
    output wire       rx_valid
);
    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start), .tx_data(tx_data),
        .tx(tx), .tx_busy(tx_busy), .tx_done(tx_done));

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx(rx),
        .rx_data(rx_data), .rx_valid(rx_valid));
endmodule
