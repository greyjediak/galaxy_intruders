`timescale 1ns / 1ps
// Hardware test: the rocket at one fixed position with its flame flickering.
// No keyboard and no game logic yet.
//
// Layers, front to back: rocket body, flame, navy background.
// Port names match the Basys 3 master XDC.

module rocket_test_top #(
    parameter int FRAMES_PER_STEP = 8       // game frames between flame frames (8 -> 7.5 changes per second)
)(
    input  logic       clk,                 // 100 MHz
    input  logic       btnC,                // centre button = reset
    output logic [3:0] vgaRed,
    output logic [3:0] vgaGreen,
    output logic [3:0] vgaBlue,
    output logic       Hsync,
    output logic       Vsync
);
    // ---- sprite sizes and colours ----
    localparam int ROCKET_W = 80,  ROCKET_H = 160;      // rocket_blue_body.mem: 80 x 160 = 12800 pixels
    localparam int FLAME_W  = 64,  FLAME_H  = 64;       // flame_4frames.mem: 4 frames of 64 x 64 = 16384 pixels
    localparam int FLAME_DX = 8,   FLAME_DY = 96;       // where the flame sits inside the rocket's 80 x 160 box
    localparam logic [11:0] KEY  = 12'hF0F;             // magenta = "nothing here"
    localparam logic [11:0] NAVY = 12'h223;             // background

    // ---- fixed position for this test (top-left corner of the rocket), roughly centred ----
    localparam int ROCKET_X = 280;                      // (640 - 80) / 2
    localparam int ROCKET_Y = 160;                      // (480 - 160) / 2

    logic rst;
    assign rst = btnC;

    // ---- VGA timing ----
    logic       hsync_c, vsync_c, video_on, pix_tick, frame_tick;
    logic [9:0] x, y;
    logic [11:0] star_data;
    
    vga_controller u_vga (
        .clk(clk), .rst(rst), .hsync(hsync_c), .vsync(vsync_c), .video_on(video_on),
        .pix_tick(pix_tick), .frame_tick(frame_tick), .x(x), .y(y)
    );

    // ---- flame animation: step to the next of 4 frames every FRAMES_PER_STEP game frames ----
    logic [1:0] anim;
    logic [$clog2(FRAMES_PER_STEP+1)-1:0] anim_cnt;
    always_ff @(posedge clk) begin
        if (rst) begin
            anim     <= '0;
            anim_cnt <= '0;
        end else if (frame_tick) begin
            if (anim_cnt == FRAMES_PER_STEP - 1) begin
                anim_cnt <= '0;
                anim     <= anim + 1'b1;                // 0,1,2,3,0,... wraps on its own
            end else begin
                anim_cnt <= anim_cnt + 1'b1;
            end
        end
    end

    // ---- stage 0: is this pixel inside each sprite's box, and which sprite pixel is it? ----
    logic        in_rocket, in_flame;
    logic [9:0]  rk_col, rk_row, fl_col, fl_row;
    logic [13:0] rk_addr, fl_addr;

    assign in_rocket = (x >= ROCKET_X) && (x < ROCKET_X + ROCKET_W) &&
                       (y >= ROCKET_Y) && (y < ROCKET_Y + ROCKET_H);
    assign rk_col    = x - ROCKET_X;
    assign rk_row    = y - ROCKET_Y;
    assign rk_addr   = rk_row * ROCKET_W + rk_col;      // row * 80 + column

    assign in_flame  = (x >= ROCKET_X + FLAME_DX) && (x < ROCKET_X + FLAME_DX + FLAME_W) &&
                       (y >= ROCKET_Y + FLAME_DY) && (y < ROCKET_Y + FLAME_DY + FLAME_H);
    assign fl_col    = x - (ROCKET_X + FLAME_DX);
    assign fl_row    = y - (ROCKET_Y + FLAME_DY);
    assign fl_addr   = {anim, fl_row[5:0], fl_col[5:0]}; // frame * 4096 + row * 64 + column

    // ---- stage 1: the ROMs answer one clk later, so delay the flags by one clk to match ----
    logic [11:0] rk_data, fl_data;
    scroll_background u_bg (.clk(clk), .rst(rst), .x(x), .y(y), .frame_tick(frame_tick), .rgb(star_data));
    read_sprite_mem #(.DEPTH(ROCKET_W*ROCKET_H), .MEM_FILE("rocket_blue.mem")) u_rocket_rom (.clk(clk), .addr(rk_addr), .data(rk_data));
    read_sprite_mem #(.DEPTH(4*FLAME_W*FLAME_H), .MEM_FILE("flame_4_frame.mem"))    u_flame_rom  (.clk(clk), .addr(fl_addr), .data(fl_data));

    logic in_rocket_d, in_flame_d, video_on_d, hsync_d, vsync_d;
    always_ff @(posedge clk) begin
        in_rocket_d <= in_rocket;
        in_flame_d  <= in_flame;
        video_on_d  <= video_on;
        hsync_d     <= hsync_c;                         // controller syncs are already 1 clk behind x/y;
        vsync_d     <= vsync_c;                         // one more here keeps them level with the colour
    end

    // ---- stage 2: pick the front-most layer that is not transparent, and register it ----
    logic [11:0] rgb_next, rgb_reg;
    always_comb begin
        if (!video_on_d)                          rgb_next = 12'h000;   // blanking must be black
        else if (in_rocket_d && rk_data != KEY)   rgb_next = rk_data;   // rocket in front
        else if (in_flame_d  && fl_data != KEY)   rgb_next = fl_data;   // flame behind it
        else                                      rgb_next = star_data; // background
    end
    always_ff @(posedge clk) begin
        if (rst) rgb_reg <= 12'h000;
        else     rgb_reg <= rgb_next;
    end

    assign vgaRed   = rgb_reg[11:8];
    assign vgaGreen = rgb_reg[7:4];
    assign vgaBlue  = rgb_reg[3:0];
    assign Hsync    = hsync_d;
    assign Vsync    = vsync_d;
endmodule