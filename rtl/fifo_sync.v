`timescale 1ns/1ps
// fifo_sync.v - FIFO dong bo, doc kieu "first-word fall-through":
//   dout luon la phan tu dau hang khi empty = 0; pop = lay phan tu do ra.
//   push khi full va pop khi empty bi bo qua.
module fifo_sync #(
    parameter integer WIDTH = 8,
    parameter integer AW    = 6              // do sau = 2^AW
)(
    input  wire             clk,
    input  wire             rst_n,
    input  wire             push,
    input  wire [WIDTH-1:0] din,
    input  wire             pop,
    output wire [WIDTH-1:0] dout,
    output wire             empty,
    output wire             full,
    output reg  [AW:0]      count
);
    reg [WIDTH-1:0] mem [0:(1<<AW)-1];
    reg [AW-1:0] wp, rp;

    assign empty = (count == 0);
    assign full  = (count == (1 << AW));
    assign dout  = mem[rp];

    wire do_push = push && !full;
    wire do_pop  = pop  && !empty;

    always @(posedge clk) if (do_push) mem[wp] <= din;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wp <= 0; rp <= 0; count <= 0;
        end else begin
            if (do_push) wp <= wp + 1'b1;
            if (do_pop)  rp <= rp + 1'b1;
            count <= count + do_push - do_pop;
        end
    end
endmodule
