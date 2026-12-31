`timescale 1ns/1ps

module tb_top;

    import uvm_pkg::*;
    import ddr5_pkg::*;
    import ddr5_test_pkg::*;

    logic ck      = 1'b0;
    logic reset_n = 1'b0;
    int   speed;
    int   half_ps;

    initial begin
        if (!$value$plusargs("SPEED=%d", speed))
            speed = 4800;
        half_ps = 1_000_000 / speed;  // half a clock is one data beat
        forever #(half_ps * 1ps) ck = ~ck;
    end

    initial begin
        #20ns reset_n = 1'b1;
    end

    ddr5_if bus (.ck(ck), .reset_n(reset_n));

    ddr5_sva u_sva (
        .ck      (ck),
        .reset_n (reset_n),
        .cs_n    (bus.cs_n),
        .ca      (bus.ca)
    );

    initial begin
        uvm_config_db #(virtual ddr5_if)::set(null, "uvm_test_top.*", "vif", bus);
        run_test("ddr5_full_test");
    end

endmodule
