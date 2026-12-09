module vga_timing (
  input  wire       clk,
  output reg  [9:0] x      = 10'd0,
  output reg  [9:0] y      = 10'd0,
  output wire       active,
  output wire       hs_n,
  output wire       vs_n
);

  reg px_en = 1'b0; // divisor 50 MHz -> 25 MHz

  always @(posedge clk) begin
    px_en <= ~px_en;
    if (px_en) begin
      if (x == 10'd799) begin
        x <= 10'd0;
        if (y == 10'd524)
          y <= 10'd0;
        else
          y <= y + 1'b1;
      end else begin
        x <= x + 1'b1;
      end
    end
  end

  assign active = (x < 10'd640) && (y < 10'd480);
  assign hs_n   = ~((x >= 10'd656) && (x < 10'd752));
  assign vs_n   = ~((y >= 10'd490) && (y < 10'd492));

endmodule
