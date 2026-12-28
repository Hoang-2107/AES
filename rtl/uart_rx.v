`timescale 1ns/1ps
// uart_rx.v - Bo thu UART 8N1
//   CLKS_PER_BIT = f_clk / baud  (100 MHz / 115200 = 868)
//   - Dong bo hoa chan rxd bang 2 flip-flop (chong metastability)
//   - Phat hien bit start (canh xuong), lay mau giua moi bit
//   - rx_valid = xung 1 chu ky khi nhan xong 1 byte co bit stop hop le
//   - Byte co bit stop = 0 bi bo, bao frame_err 1 chu ky
//   Thu tu bit tren day: start(0), D0 (LSB) ... D7, stop(1)
module uart_rx #(
    parameter integer CLKS_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rxd,
    output reg        rx_valid,
    output reg  [7:0] rx_data,
    output reg        frame_err
);
    localparam S_IDLE = 2'd0, S_START = 2'd1, S_DATA = 2'd2, S_STOP = 2'd3;

    reg [1:0]  sync;
    wire       rx = sync[1];
    reg [1:0]  st;
    reg [$clog2(CLKS_PER_BIT+1)-1:0] cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) sync <= 2'b11;
        else        sync <= {sync[0], rxd};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            st <= S_IDLE; cnt <= 0; bit_idx <= 0; shreg <= 8'd0;
            rx_valid <= 1'b0; rx_data <= 8'd0; frame_err <= 1'b0;
        end else begin
            rx_valid <= 1'b0; frame_err <= 1'b0;
            case (st)
                S_IDLE: if (!rx) begin st <= S_START; cnt <= 0; end
                // Doi nua bit roi kiem tra lai bit start (loc nhieu)
                S_START: if (cnt == CLKS_PER_BIT/2 - 1) begin
                            cnt <= 0;
                            if (!rx) begin st <= S_DATA; bit_idx <= 0; end
                            else     st <= S_IDLE;
                         end else cnt <= cnt + 1'b1;
                S_DATA:  if (cnt == CLKS_PER_BIT - 1) begin
                            cnt   <= 0;
                            shreg <= {rx, shreg[7:1]};          // LSB truoc
                            if (bit_idx == 3'd7) st <= S_STOP;
                            bit_idx <= bit_idx + 1'b1;
                         end else cnt <= cnt + 1'b1;
                S_STOP:  if (cnt == CLKS_PER_BIT - 1) begin
                            cnt <= 0; st <= S_IDLE;
                            if (rx) begin rx_valid <= 1'b1; rx_data <= shreg; end
                            else    frame_err <= 1'b1;
                         end else cnt <= cnt + 1'b1;
            endcase
        end
    end
endmodule
