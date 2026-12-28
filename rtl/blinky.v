// blinky.v - Kiem tra toolchain: 4 LED dem nhi phan theo clock 100 MHz
module blinky (
    input  wire       clk,     // 100 MHz
    input  wire       btn,     // nut nhan: giu de reset bo dem
    output wire [3:0] led
);
    reg [26:0] cnt = 27'd0;
    always @(posedge clk) begin
        if (btn) cnt <= 27'd0;
        else     cnt <= cnt + 27'd1;
    end
    assign led = cnt[26:23];   // LED0 doi trang thai ~ moi 0,08 s
endmodule
