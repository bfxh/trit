// 5-trit tryte × tryte 点积：组合逻辑，输入为 trit-core 的规范打包字节。
// 字节 = d0 + 3*d1 + 9*d2 + 27*d3 + 81*d4，d_i ∈ {0,1,2}，值 = d_i - 1。
// 非规范字节（243..255）时 valid=0。
module tryte_mac (
    input  wire [7:0] a,
    input  wire [7:0] b,
    output wire signed [4:0] dot,
    output wire valid
);

    function automatic signed [1:0] trit_at(input [7:0] v, input [2:0] idx);
        reg [7:0] tmp;
        begin
            tmp = v;
            case (idx)
                3'd0: trit_at = (tmp % 8'd3) - 8'd1;
                3'd1: trit_at = ((tmp / 8'd3) % 8'd3) - 8'd1;
                3'd2: trit_at = ((tmp / 8'd9) % 8'd3) - 8'd1;
                3'd3: trit_at = ((tmp / 8'd27) % 8'd3) - 8'd1;
                default: trit_at = ((tmp / 8'd81) % 8'd3) - 8'd1;
            endcase
        end
    endfunction

    wire signed [1:0] a0 = trit_at(a, 3'd0);
    wire signed [1:0] a1 = trit_at(a, 3'd1);
    wire signed [1:0] a2 = trit_at(a, 3'd2);
    wire signed [1:0] a3 = trit_at(a, 3'd3);
    wire signed [1:0] a4 = trit_at(a, 3'd4);
    wire signed [1:0] b0 = trit_at(b, 3'd0);
    wire signed [1:0] b1 = trit_at(b, 3'd1);
    wire signed [1:0] b2 = trit_at(b, 3'd2);
    wire signed [1:0] b3 = trit_at(b, 3'd3);
    wire signed [1:0] b4 = trit_at(b, 3'd4);

    wire signed [2:0] p0 = a0 * b0;
    wire signed [2:0] p1 = a1 * b1;
    wire signed [2:0] p2 = a2 * b2;
    wire signed [2:0] p3 = a3 * b3;
    wire signed [2:0] p4 = a4 * b4;

    assign dot = $signed(p0) + $signed(p1) + $signed(p2) + $signed(p3) + $signed(p4);
    assign valid = (a <= 8'd242) && (b <= 8'd242);

endmodule
