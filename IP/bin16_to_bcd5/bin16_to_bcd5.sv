module bin16_to_bcd5 (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start,
    input  logic [15:0] bin_in,

    output logic        busy,
    output logic        done,
    output logic [19:0] bcd_out
);
  logic [15:0] data;
  logic [4:0] cnt;
  logic [4:0][3:0] tmp_bcd;
  logic [4:0][3:0] next_bcd;
  always_comb begin
    next_bcd  = tmp_bcd;
    for(int i = 0; i < 5; i++)begin
      if(tmp_bcd[i] >= 5)begin
        next_bcd[i] = tmp_bcd[i] + 4'd3;
      end
    end
    next_bcd = next_bcd << 1;
    next_bcd[0][0] = data[15 - cnt];
  end

  always_ff@(posedge clk)begin
    if(!rst_n)begin
      cnt  <= '0;
      data <= '0;
      busy <= '0;
      done <= '0;
      bcd_out <= '0;
      tmp_bcd <= '0;
    end else begin
      done <= '0;
      if(start && (!busy))begin
        data <= bin_in;
        busy <= 1'b1;
        cnt  <= '0;
        tmp_bcd <= '0;
      end
      if(busy)begin
        cnt <= cnt + 4'b1;
        if(cnt < 15)begin
          tmp_bcd <= next_bcd;
        end else begin
          bcd_out <= next_bcd;
          busy <= '0;
          done <= 1'b1;
        end
      end
    end
  end
endmodule
