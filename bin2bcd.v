module bin2bcd (
  input  wire       clk,
  input  wire [7:0] bin,
  output reg  [3:0] hundreds,
  output reg  [3:0] tens,
  output reg  [3:0] units
);

  reg [7:0] d1 = 0;
  reg [1:0] h1 = 0;

  reg [6:0] r2 = 0;
  reg [1:0] h2 = 0;

  reg [3:0] t3 = 0;
  reg [6:0] r3 = 0;
  reg [1:0] h3 = 0;

  always @(posedge clk) begin
    // estágio 1
    d1 <= bin;
    h1 <= (bin * 41) >> 12; // / 4096

    // estágio 2
    r2 <= d1 - 100 * h1;
    h2 <= h1;

    // estágio 3
    t3 <= (r2 * 205) >> 11; // / 2048
    r3 <= r2;
    h3 <= h2;

    // estágio 4
    hundreds <= {2'b00, h3};
    tens     <= t3;
    units    <= r3 - 10 * t3;
  end

endmodule
