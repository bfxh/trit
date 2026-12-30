// 串行 tryte GEMV：y[r] = sum_g dot(w[r][g], x[g])，权重 5 trits/byte。
// 同步读存储器（每拍取一个 5-trit 组，下一拍做 MAC），便于综合成 BRAM。
// 吞吐：ROWS*GPR + 2 拍出全部结果；无流水线、无 DSP 推断。
module tryte_gemv #(
    parameter ROWS = 8,
    parameter COLS = 10,
    parameter GPR  = (COLS + 4) / 5
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire              start,
    output reg signed [15:0] y_data,
    output reg               y_we,
    output reg  [15:0]       y_addr,
    output reg               done,
    output reg               busy,
    // 权重/激活加载口（上板时由 UART/DMA 写入；仿真时置 0）
    input  wire              we_w,
    input  wire [31:0]       addr_w,
    input  wire [7:0]        din_w,
    input  wire              we_x,
    input  wire [31:0]       addr_x,
    input  wire [7:0]        din_x
);

    localparam ROW_W  = (ROWS <= 1) ? 1 : $clog2(ROWS);
    localparam GRP_W  = (GPR <= 1) ? 1 : $clog2(GPR);
    localparam WIDX_W = (ROWS * GPR <= 1) ? 1 : $clog2(ROWS * GPR);
    localparam [ROW_W-1:0] LAST_ROW = ROWS - 1;
    localparam [GRP_W-1:0] LAST_GROUP = GPR - 1;

    reg [7:0] w_mem [0:ROWS*GPR-1];
    reg [7:0] x_mem [0:GPR-1];

    initial begin
        $readmemh("weights.hex", w_mem);
        $readmemh("x.hex", x_mem);
    end

    reg [ROW_W-1:0] fetch_row;
    reg [GRP_W-1:0] fetch_group;
    reg             fetch_valid;

    reg [ROW_W-1:0] prev_row;
    reg [GRP_W-1:0] prev_group;
    reg             prev_valid;

    reg [7:0] q_w;
    reg [7:0] q_x;
    reg signed [15:0] acc;

    wire [WIDX_W-1:0] fetch_row_idx = {{(WIDX_W-ROW_W){1'b0}}, fetch_row};
    wire [WIDX_W-1:0] fetch_grp_idx = {{(WIDX_W-GRP_W){1'b0}}, fetch_group};
    wire [WIDX_W-1:0] w_index = fetch_row_idx * GPR[WIDX_W-1:0] + fetch_grp_idx;

    wire signed [4:0] dot;
    wire valid;

    tryte_mac u_mac (
        .a(q_w),
        .b(q_x),
        .dot(dot),
        .valid(valid)
    );

    wire signed [15:0] acc_next = acc + {{11{dot[4]}}, dot};

    // 读、写分开的同步口，便于 Yosys 推断分布式 RAM / BRAM。
    always @(posedge clk) begin
        if (we_w) w_mem[addr_w[WIDX_W-1:0]] <= din_w;
        if (we_x) x_mem[addr_x[GRP_W-1:0]] <= din_x;
    end

    always @(posedge clk) begin
        q_w <= w_mem[w_index];
        q_x <= x_mem[fetch_group];
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fetch_row <= {ROW_W{1'b0}};
            fetch_group <= {GRP_W{1'b0}};
            fetch_valid <= 1'b0;
            prev_row <= {ROW_W{1'b0}};
            prev_group <= {GRP_W{1'b0}};
            prev_valid <= 1'b0;
            acc <= 16'sd0;
            y_data <= 16'sd0;
            y_we <= 1'b0;
            y_addr <= 16'd0;
            done <= 1'b0;
            busy <= 1'b0;
        end else begin
            y_we <= 1'b0;
            done <= 1'b0;

            if (!busy && start) begin
                fetch_row <= {ROW_W{1'b0}};
                fetch_group <= {GRP_W{1'b0}};
                fetch_valid <= 1'b1;
                prev_valid <= 1'b0;
                prev_row <= {ROW_W{1'b0}};
                prev_group <= {GRP_W{1'b0}};
                acc <= 16'sd0;
                busy <= 1'b1;
            end else if (busy) begin
                // 取数指针推进（q_w/q_x 由独立同步读口更新）
                if (fetch_valid) begin
                    prev_row <= fetch_row;
                    prev_group <= fetch_group;
                    prev_valid <= 1'b1;

                    if (fetch_group == LAST_GROUP) begin
                        if (fetch_row == LAST_ROW) begin
                            fetch_valid <= 1'b0;
                        end else begin
                            fetch_row <= fetch_row + 1'b1;
                            fetch_group <= {GRP_W{1'b0}};
                        end
                    end else begin
                        fetch_group <= fetch_group + 1'b1;
                    end
                end

                // MAC 上一拍取到的组
                if (prev_valid) begin
                    acc <= acc_next;
                    if (prev_group == LAST_GROUP) begin
                        y_data <= acc_next;
                        y_addr <= {{(16-ROW_W){1'b0}}, prev_row};
                        y_we <= 1'b1;
                        acc <= 16'sd0;
                        if (prev_row == LAST_ROW) begin
                            prev_valid <= 1'b0;
                            fetch_valid <= 1'b0;
                            busy <= 1'b0;
                            done <= 1'b1;
                        end
                    end
                end
            end
        end
    end

endmodule
