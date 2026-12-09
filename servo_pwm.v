module servo_pwm #(
  parameter integer CLK_HZ = 50_000_000,
  parameter integer MIN_US = 544,
  parameter integer MAX_US = 2400
)(
  input  wire       clk,
  input  wire       rst,
  input  wire [6:0] angle,
  output wire       pwm,
  output wire       frame_tick
);

  localparam integer CLK_PER_US  = CLK_HZ / 1_000_000;
  localparam integer PERIOD_CLKS = CLK_HZ / 50;
  localparam integer MIN_CLKS    = MIN_US * CLK_PER_US;
  localparam integer STEP_CLKS   = ((MAX_US - MIN_US) * CLK_PER_US) / 90;

  reg [19:0] cnt    = 0;
  reg [17:0] width  = MIN_CLKS;
  reg        pwm_r  = 1'b0;
  reg        tick_r = 1'b0;

  always @(posedge clk) begin
    tick_r <= 1'b0;
    if (rst) begin
      cnt   <= 0;
      pwm_r <= 1'b0;
      width <= MIN_CLKS;
    end else begin
      if (cnt == PERIOD_CLKS - 1)
        cnt <= 0;
      else
        cnt <= cnt + 1;

      if (cnt == 0) begin
        width  <= MIN_CLKS + angle * STEP_CLKS;
        tick_r <= 1'b1;
      end

      if (cnt < width)
        pwm_r <= 1'b1;
      else
        pwm_r <= 1'b0;
    end
  end

  assign pwm        = pwm_r;
  assign frame_tick = tick_r;

endmodule
