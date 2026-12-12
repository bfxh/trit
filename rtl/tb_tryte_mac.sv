`timescale 1ns / 1ps

module tb_tryte_mac;
    reg  [7:0] a, b;
    wire signed [4:0] dot;
    wire valid;

    integer ai, bi, exp, errors;

    tryte_mac dut (
        .a(a),
        .b(b),
        .dot(dot),
        .valid(valid)
    );

    function integer dot_ref(input integer av, input integer bv);
        integer i, da, db, sum;
        begin
            sum = 0;
            for (i = 0; i < 5; i = i + 1) begin
                da = av % 3;
                db = bv % 3;
                av = av / 3;
                bv = bv / 3;
                sum = sum + (da - 1) * (db - 1);
            end
            dot_ref = sum;
        end
    endfunction

    initial begin
        errors = 0;
        for (ai = 0; ai < 243; ai = ai + 1) begin
            for (bi = 0; bi < 243; bi = bi + 1) begin
                a = ai[7:0];
                b = bi[7:0];
                #1;
                exp = dot_ref(ai, bi);
                if (!valid) begin
                    errors = errors + 1;
                    if (errors <= 5) $display("VALID LOW a=%0d b=%0d", ai, bi);
                end
                if ($signed(dot) != exp) begin
                    errors = errors + 1;
                    if (errors <= 5) $display("DOT MISMATCH a=%0d b=%0d got=%0d exp=%0d", ai, bi, $signed(dot), exp);
                end
            end
        end

        // 非规范字节必须报 valid=0
        for (ai = 243; ai < 256; ai = ai + 1) begin
            for (bi = 0; bi < 243; bi = bi + 1) begin
                a = ai[7:0];
                b = bi[7:0];
                #1;
                if (valid) begin
                    errors = errors + 1;
                    if (errors <= 10) $display("VALID HIGH a=%0d b=%0d", ai, bi);
                end
            end
        end

        if (errors == 0) begin
            $display("TRYTE_MAC PASS cases=59049 invalid_cases=3159");
        end else begin
            $display("TRYTE_MAC FAIL errors=%0d", errors);
        end
        $finish;
    end
endmodule
