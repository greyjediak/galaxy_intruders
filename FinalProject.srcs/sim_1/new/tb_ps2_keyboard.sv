`timescale 1ns / 1ps

module tb_ps2_keyboard;
    logic       clk = 1'b0;
    logic       rst = 1'b1;
    logic       ps2_clk  = 1'b1;   // PS/2 lines idle high
    logic       ps2_data = 1'b1;
    logic       tick = 1'b0;
    localparam int TICK_DIV      = 100;   // 100 clk cycles of 10 ns = one 1 us tick
    localparam int TIMEOUT_TICKS = 200;   // must match ps2_rx: 200 ticks = 200 us

    localparam real HALF_FAST = 30_003.7;  // ~16.7 kHz (60 us per bit), fastest allowed
    localparam real HALF_TYP  = 40_003.7;  // ~12.5 kHz (80 us per bit), typical
    localparam real HALF_SLOW = 50_003.7;  // ~10 kHz  (100 us per bit), slowest allowed

    logic       data_s, clk_fall;
    logic [7:0] data;
    logic       valid, frame_err, timeout;

    // clock it
    always #5 clk = ~clk;

    // 1 us tick. Stands in for tick_generator until that module is written.
    int tick_cnt = 0;
    always_ff @(posedge clk) begin
        if (tick_cnt == TICK_DIV - 1) begin
            tick_cnt <= 0;
            tick     <= 1'b1;
        end else begin
            tick_cnt <= tick_cnt + 1;
            tick     <= 1'b0;
        end
    end

    ps2_sync u_sync (
        .clk      (clk),
        .rst      (rst),
        .ps2_clk  (ps2_clk),
        .ps2_data (ps2_data),
        .data_s   (data_s),
        .clk_fall (clk_fall)
    );

    ps2_rx #(.TIMEOUT_TICKS(TIMEOUT_TICKS)) u_rx (
        .clk       (clk),
        .rst       (rst),
        .clk_fall  (clk_fall),
        .data_s    (data_s),
        .tick      (tick),
        .data      (data),
        .valid     (valid),
        .frame_err (frame_err),
        .timeout   (timeout)
    );

    int         n_valid = 0, n_err = 0, n_timeout = 0;
    logic [7:0] last_data = 8'h00;
    logic       valid_q = 1'b0, err_q = 1'b0, timeout_q = 1'b0;

    int errors = 0;
    int checks = 0;

    always @(posedge clk) begin
        if (valid) begin
            n_valid   <= n_valid + 1;
            last_data <= data;
        end
        if (frame_err) n_err     <= n_err + 1;
        if (timeout)   n_timeout <= n_timeout + 1;

        // every output must be a pulse exactly one clock cycle wide
        valid_q   <= valid;
        err_q     <= frame_err;
        timeout_q <= timeout;
        if (valid && valid_q) begin
            $display("FAIL [%0t] valid stayed high for more than one cycle", $time);
            errors <= errors + 1;
        end
        if (frame_err && err_q) begin
            $display("FAIL [%0t] frame_err stayed high for more than one cycle", $time);
            errors <= errors + 1;
        end
        if (timeout && timeout_q) begin
            $display("FAIL [%0t] timeout stayed high for more than one cycle", $time);
            errors <= errors + 1;
        end
    end

    task automatic ps2_bit(input logic b, input real half);
        ps2_data = b;
        #(half);
        ps2_clk = 1'b0;
        #(half);
        ps2_clk = 1'b1;
    endtask

    // One 11-bit frame: start, 8 data bits (LSB first), parity, stop.
    //   start_bit / stop_bit: normally 0 and 1; pass other values to inject errors
    //   flip_parity: 1 sends the wrong parity bit
    task automatic send_frame(
        input logic [7:0] b,
        input real        half,
        input logic       start_bit   = 1'b0,
        input logic       flip_parity = 1'b0,
        input logic       stop_bit    = 1'b1
    );
        logic parity;
        parity = ~(^b) ^ flip_parity; // odd parity: data + parity has an odd number of 1s
        ps2_bit(start_bit, half);
        for (int i = 0; i < 8; i++) ps2_bit(b[i], half);
        ps2_bit(parity, half);
        ps2_bit(stop_bit, half);
        ps2_data = 1'b1;// release the line
    endtask

    // Only first n bits of a frame, keyboard then going quiet
    task automatic send_partial(input logic [7:0] b, input int n, input real half);
        logic [10:0] bits;
        bits = {1'b1, ~(^b), b, 1'b0};    // bits[0] is the start bit
        for (int i = 0; i < n; i++) ps2_bit(bits[i], half);
        ps2_data = 1'b1;
    endtask

    task automatic wait_us(input int us);
        #(us * 1000.0);
    endtask

    int snap_valid, snap_err, snap_timeout;

    // remember counters before test
    task automatic snapshot();
        @(posedge clk);
        snap_valid   = n_valid;
        snap_err     = n_err;
        snap_timeout = n_timeout;
    endtask

    task automatic check(
        input string      name,
        input int         exp_valid,
        input int         exp_err,
        input int         exp_timeout,
        input logic [7:0] exp_data = 8'h00   // only compared when exp_valid > 0
    );
        int dv, de, dt;
        bit ok;
        repeat (20) @(posedge clk);          // let the last pulse reach the counters
        dv = n_valid   - snap_valid;
        de = n_err     - snap_err;
        dt = n_timeout - snap_timeout;
        ok = (dv == exp_valid) && (de == exp_err) && (dt == exp_timeout);
        if (ok && exp_valid > 0 && last_data !== exp_data) ok = 0;
        checks++;
        if (ok) begin
            $display("pass  %s", name);
        end else begin
            errors++;
            $display("FAIL  %s", name);
            $display("        valid: got %0d, expected %0d", dv, exp_valid);
            $display("    frame_err: got %0d, expected %0d", de, exp_err);
            $display("      timeout: got %0d, expected %0d", dt, exp_timeout);
            if (exp_valid > 0)
                $display("         data: got %02h, expected %02h", last_data, exp_data);
        end
    endtask

    // Send one good byte and expect exactly one valid pulse carrying it.
    task automatic good_byte(input logic [7:0] b, input real half, input string name);
        snapshot();
        send_frame(b, half);
        check(name, 1, 0, 0, b);
        wait_us(300);
    endtask

    initial begin
        // Reset, then make sure the receiver is silent while the lines idle.
        repeat (10) @(posedge clk);
        rst = 1'b0;
        snapshot();
        wait_us(500);
        check("1. idle lines produce no output", 0, 0, 0);
        if (valid === 1'bx || frame_err === 1'bx || timeout === 1'bx) begin
            errors++;
            $display("FAIL  an output is X after reset");
        end

        // Good bytes: the scan codes the game uses, the prefixes, and
        //    bit patterns that stress the shift direction and parity.
        good_byte(8'h1C, HALF_TYP, "2a. good byte 1C (A)");
        good_byte(8'h23, HALF_TYP, "2b. good byte 23 (D)");
        good_byte(8'h29, HALF_TYP, "2c. good byte 29 (Space)");
        good_byte(8'h5A, HALF_TYP, "2d. good byte 5A (Enter)");
        good_byte(8'h6B, HALF_TYP, "2e. good byte 6B (Left)");
        good_byte(8'h74, HALF_TYP, "2f. good byte 74 (Right)");
        good_byte(8'hE0, HALF_TYP, "2g. good byte E0 (extended prefix)");
        good_byte(8'hF0, HALF_TYP, "2h. good byte F0 (break prefix)");
        good_byte(8'h00, HALF_TYP, "2i. good byte 00 (all zeros)");
        good_byte(8'hFF, HALF_TYP, "2j. good byte FF (all ones)");
        good_byte(8'h01, HALF_TYP, "2k. good byte 01 (only bit 0: catches reversed bit order)");
        good_byte(8'h80, HALF_TYP, "2l. good byte 80 (only bit 7: catches reversed bit order)");


        snapshot();
        send_frame(8'h1C, HALF_TYP, 1'b0, 1'b1, 1'b1);
        check("wrong parity bit is rejected", 0, 1, 0);
        wait_us(300);

        snapshot();
        send_frame(8'h1C, HALF_TYP, 1'b0, 1'b0, 1'b0);
        check("stop bit of 0 is rejected", 0, 1, 0);
        wait_us(300);

        snapshot();
        send_frame(8'h1C, HALF_TYP, 1'b1, 1'b0, 1'b1);
        check("start bit of 1 is rejected", 0, 1, 0);
        wait_us(300);

        // receiver still works after error
        good_byte(8'h29, HALF_TYP, "good byte right after three bad frames");

        // stalled frame test
        snapshot();
        send_partial(8'h6B, 5, HALF_TYP);
        wait_us(150);
        check("no timeout yet 150 us after the last bit", 0, 0, 0);
        wait_us(150);
        check("exactly one timeout by 300 us", 0, 0, 1);
        wait_us(1000);
        check(" timeout does not repeat while idle", 0, 0, 1);

        //reset in middle of frame
        snapshot();
        send_partial(8'hFF, 4, HALF_TYP);
        @(posedge clk); rst = 1'b1;
        repeat (5) @(posedge clk);
        rst = 1'b0;
        wait_us(400);
        check("reset mid-frame: no output, no timeout", 0, 0, 0);
        good_byte(8'h1C, HALF_TYP, "good byte after a mid-frame reset");


        $display("-------------------------");
        if (errors == 0)
            $display("ALL %0d CHECKS PASSED", checks);
        else
            $display("%0d errors(S) in %0d checks", errors, checks);
        $display("-------------------------");
        $finish;
    end

    initial begin
        #100_000_000;
        $display("FAIL  testbench ran past 100 ms; something is stuck");
        $finish;
    end

endmodule