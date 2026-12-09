module target_plot (
  input  wire        clk,
  input  wire        clear,
  input  wire        meas_valid,
  input  wire [6:0]  meas_angle,
  input  wire [7:0]  meas_dist,
  input  wire        meas_hit,
  output wire        we,
  output wire [15:0] waddr,
  output wire        wdata
);

  `include "radar_pkg.vh"
  `include "radar_funcs.vh"

  localparam [2:0] S_IDLE  = 3'd0,
                   S_ERASE = 3'd1,
                   S_CALC1 = 3'd2,
                   S_CALC2 = 3'd3,
                   S_CALC3 = 3'd4,
                   S_DRAW  = 3'd5,
                   S_CLEAR = 3'd6;

  localparam [15:0] P_RAM_COLS = `RAM_COLS;

  reg [2:0]  state = S_CLEAR;
  reg [15:0] prev_addr [0:90];
  reg [90:0] prev_valid = 91'd0;

  reg [6:0]  a_i   = 0;
  reg [7:0]  d_i   = 0;
  reg        hit_r = 1'b0;
  reg [1:0]  k     = 0;

  reg signed [16:0] prod_x = 0;
  reg signed [16:0] prod_y = 0;
  reg        [8:0]  x_r    = 0;
  reg        [7:0]  y_r    = 0;
  reg        [15:0] addr_r = 16'd0;

  reg [15:0] clr_cnt = 16'd0;

  reg        we_r    = 1'b0;
  reg [15:0] waddr_r = 16'd0;
  reg        wdata_r = 1'b0;

  function [15:0] blob_off;
    input [1:0] n;
    begin
      case (n)
        2'd0:    blob_off = 16'd0;
        2'd1:    blob_off = 16'd1;
        2'd2:    blob_off = P_RAM_COLS;
        default: blob_off = P_RAM_COLS + 16'd1;
      endcase
    end
  endfunction

  always @(posedge clk) begin
    we_r <= 1'b0;

    if (clear) begin
      clr_cnt <= 16'd0;
      k       <= 2'd0;
      state   <= S_CLEAR;
    end else begin
      case (state)
        S_IDLE: begin
          if (meas_valid) begin
            a_i   <= meas_angle;
            d_i   <= meas_dist;
            hit_r <= meas_hit;
            k     <= 2'd0;
            state <= S_ERASE;
          end
        end

        S_ERASE: begin
          if (prev_valid[a_i]) begin
            we_r    <= 1'b1;
            wdata_r <= 1'b0;
            waddr_r <= prev_addr[a_i] + blob_off(k);
          end
          if (k == 2'd3) begin
            k <= 2'd0;
            if (hit_r) begin
              state <= S_CALC1;
            end else begin
              prev_valid[a_i] <= 1'b0;
              state <= S_IDLE;
            end
          end else begin
            k <= k + 1'b1;
          end
        end

        S_CALC1: begin
          prod_x <= $signed({1'b0, d_i}) * cos_q(a_i);
          prod_y <= $signed({1'b0, d_i}) * sin_q(a_i);
          state  <= S_CALC2;
        end

        S_CALC2: begin
          x_r   <= `CX0 + ((prod_x + 17'sd128 + 17'sd65536) >>> 8) - 256;
          y_r   <= (prod_y + 17'sd128) >>> 8;
          state <= S_CALC3;
        end

        S_CALC3: begin
          addr_r <= y_r * `RAM_COLS + x_r;
          state  <= S_DRAW;
        end

        S_DRAW: begin
          we_r    <= 1'b1;
          wdata_r <= 1'b1;
          waddr_r <= addr_r + blob_off(k);
          if (k == 2'd3) begin
            k               <= 2'd0;
            prev_addr[a_i]  <= addr_r;
            prev_valid[a_i] <= 1'b1;
            state           <= S_IDLE;
          end else begin
            k <= k + 1'b1;
          end
        end

        S_CLEAR: begin
          we_r    <= 1'b1;
          wdata_r <= 1'b0;
          waddr_r <= clr_cnt;
          if (clr_cnt == `RAM_DEPTH - 1) begin
            clr_cnt    <= 16'd0;
            prev_valid <= 91'd0;
            state      <= S_IDLE;
          end else begin
            clr_cnt <= clr_cnt + 1'b1;
          end
        end

        default: state <= S_IDLE;
      endcase
    end
  end

  assign we    = we_r;
  assign waddr = waddr_r;
  assign wdata = wdata_r;

endmodule
