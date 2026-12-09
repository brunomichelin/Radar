module radar_ctrl #(
  parameter integer CLK_MHZ      = 50,
  parameter integer SETTLE_US    = 35000,
  parameter integer MAX_RANGE_CM = 150
)(
  input  wire       clk,
  input  wire       rst,
  input  wire       hold,
  input  wire       frame_tick,
  input  wire       echo,
  output wire       trig,
  output wire [6:0] angle,
  output wire       dir_up,
  output wire       meas_valid,
  output wire [6:0] meas_angle,
  output wire [7:0] meas_dist,
  output wire       meas_hit
);

  localparam [2:0] S_WAIT_FRAME = 3'd0,
                   S_SETTLE     = 3'd1,
                   S_TRIG       = 3'd2,
                   S_WAIT_ECHO  = 3'd3,
                   S_MEASURE    = 3'd4,
                   S_REPORT     = 3'd5;

  reg [2:0] state = S_WAIT_FRAME;

  localparam [15:0] T_MAX = 16'd65535;

  reg [5:0]  us_div  = 0;
  reg        us_tick = 1'b0;
  reg [15:0] t_us    = 16'd0;
  reg [5:0]  sub_us  = 0;
  reg [7:0]  cm_cnt  = 8'd0;
  reg        echo_ok = 1'b0;

  reg [6:0]  angle_r = 7'd0;
  reg        up_r    = 1'b1;
  reg        trig_r  = 1'b0;

  reg        valid_r = 1'b0;
  reg [6:0]  mang_r  = 7'd0;
  reg [7:0]  mdist_r = 8'd0;
  reg        mhit_r  = 1'b0;

  always @(posedge clk) begin
    if (us_div == CLK_MHZ - 1) begin
      us_div  <= 0;
      us_tick <= 1'b1;
    end else begin
      us_div  <= us_div + 1;
      us_tick <= 1'b0;
    end

    valid_r <= 1'b0;
    if (us_tick && t_us != T_MAX)
      t_us <= t_us + 1'b1;

    if (rst) begin
      state   <= S_WAIT_FRAME;
      angle_r <= 7'd0;
      up_r    <= 1'b1;
      trig_r  <= 1'b0;
      t_us    <= 16'd0;
    end else begin
      case (state)
        S_WAIT_FRAME: begin
          if (frame_tick) begin
            if (!hold) begin
              if (up_r) begin
                if (angle_r == 7'd90) begin
                  up_r    <= 1'b0;
                  angle_r <= angle_r - 1'b1;
                end else begin
                  angle_r <= angle_r + 1'b1;
                end
              end else begin
                if (angle_r == 7'd0) begin
                  up_r    <= 1'b1;
                  angle_r <= angle_r + 1'b1;
                end else begin
                  angle_r <= angle_r - 1'b1;
                end
              end
            end
            t_us  <= 16'd0;
            state <= S_SETTLE;
          end
        end

        S_SETTLE: begin
          if (t_us >= SETTLE_US && (!echo || t_us >= SETTLE_US + 25000)) begin
            trig_r <= 1'b1;
            mang_r <= angle_r;
            t_us   <= 16'd0;
            state  <= S_TRIG;
          end
        end

        S_TRIG: begin
          if (t_us >= 12) begin
            trig_r <= 1'b0;
            t_us   <= 16'd0;
            state  <= S_WAIT_ECHO;
          end
        end

        S_WAIT_ECHO: begin
          if (echo) begin
            sub_us <= 0;
            cm_cnt <= 8'd0;
            state  <= S_MEASURE;
          end else if (t_us >= 6000) begin
            echo_ok <= 1'b0;
            state   <= S_REPORT;
          end
        end

        S_MEASURE: begin
          if (!echo) begin
            echo_ok <= 1'b1;
            state   <= S_REPORT;
          end else if (cm_cnt >= MAX_RANGE_CM + 10) begin
            echo_ok <= 1'b0;
            state   <= S_REPORT;
          end else if (us_tick) begin
            if (sub_us == 57) begin
              sub_us <= 0;
              cm_cnt <= cm_cnt + 1'b1;
            end else begin
              sub_us <= sub_us + 1;
            end
          end
        end

        S_REPORT: begin
          valid_r <= 1'b1;
          mdist_r <= echo_ok ? cm_cnt : 8'd0;
          if (echo_ok && cm_cnt >= 2 && cm_cnt <= MAX_RANGE_CM)
            mhit_r <= 1'b1;
          else
            mhit_r <= 1'b0;
          state <= S_WAIT_FRAME;
        end

        default: state <= S_WAIT_FRAME;
      endcase
    end
  end

  assign trig       = trig_r;
  assign angle      = angle_r;
  assign dir_up     = up_r;
  assign meas_valid = valid_r;
  assign meas_angle = mang_r;
  assign meas_dist  = mdist_r;
  assign meas_hit   = mhit_r;

endmodule
