`timescale 1ns/1ps

// Command pins of one DDR5 rank. Data pins are not part of this VIP.
interface ddr5_if (input logic ck, input logic reset_n);

    logic        cs_n;
    logic [13:0] ca;

    clocking drv_cb @(posedge ck);
        default input #1step output #0.1ns;
        output cs_n, ca;
    endclocking

    clocking mon_cb @(posedge ck);
        default input #1step;
        input cs_n, ca, reset_n;
    endclocking

endinterface
