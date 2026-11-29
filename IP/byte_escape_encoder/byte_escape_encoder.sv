module byte_escape_encoder (
    input  logic       clk,
    input  logic       rst_n,

    input  logic       in_valid,
    output logic       in_ready,
    input  logic [7:0] in_data,
    input  logic       in_last,

    output logic       out_valid,
    input  logic       out_ready,
    output logic [7:0] out_data,
    output logic       out_last
);
  logic in_hs, out_hs;
  assign in_ready = !out_valid || (out_hs && !flag_buff);
  assign in_hs = in_valid && in_ready;
  assign out_hs = out_valid && out_ready;
  
  logic flag;
  logic flag_buff;
  assign flag = (in_data == 8'h7E)||(in_data == 8'h7D);
  logic [7:0] next_data;
  logic [7:0] data_buff;
  assign next_data = ((in_data == 8'h7E)||(in_data == 8'h7D))?
                     8'h7D : in_data;
  logic next_last;
  logic last_buff;
  assign next_last = ((in_data == 8'h7E)||(in_data == 8'h7D))?
                     '0 : in_last;
  
  always_ff@(posedge clk)begin
    if(!rst_n)begin
      out_valid <= '0;
      out_data  <= '0;
      out_last  <= '0;
      flag_buff <= '0;
      data_buff <= '0;
    end else begin
      if(out_hs)begin
        out_valid <= '0;
        out_data  <= '0;
        out_last  <= '0;
        if(flag_buff)begin
          out_valid <= 1'b1;
          out_data  <= (data_buff ^ 8'h20);
          out_last  <= last_buff;
          flag_buff <= '0;
        end
      end 
      if(in_hs)begin
        out_last <= next_last;
        out_data <= next_data;
        out_valid <= 1'b1;
        flag_buff <= flag;
        data_buff <= flag ? in_data : '0;
        last_buff <= flag ? in_last : '0;
      end
    end
  end
endmodule 

