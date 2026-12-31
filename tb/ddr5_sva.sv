`timescale 1ns/1ps

// Pin-level checks of the command bus.
module ddr5_sva (
    input logic        ck,
    input logic        reset_n,
    input logic        cs_n,
    input logic [13:0] ca
);

    logic second;  // second clock of a two-clock command

    always_ff @(posedge ck or negedge reset_n)
        if (!reset_n)
            second <= 1'b0;
        else
            second <= !second && !cs_n && !ca[1];

    default clocking cb @(posedge ck); endclocking

    A_RESET_CS: assert property (!reset_n |-> cs_n)
        else $error("[SVA_DDR5] CS_n low during reset");

    A_CS_KNOWN: assert property (disable iff (!reset_n) !$isunknown(cs_n))
        else $error("[SVA_DDR5] CS_n unknown");

    A_CA_KNOWN: assert property (disable iff (!reset_n) (!cs_n || second) |-> !$isunknown(ca))
        else $error("[SVA_DDR5] CA unknown during a command");

    // CS_n low in the second clock is not supported
    A_CS_SECOND: assert property (disable iff (!reset_n) second |-> cs_n)
        else $error("[SVA_DDR5] CS_n low in the second clock of a command");

    A_OPCODE: assert property (disable iff (!reset_n)
        (!cs_n && !second && ca[1:0] != 2'b00) |->
            ca[4:0] inside {5'b11101, 5'b01101, 5'b11011, 5'b01011, 5'b10011})
        else $error("[SVA_DDR5] command code not supported");

    // Only the 16-beat burst of the mode register is used
    A_BURST: assert property (disable iff (!reset_n)
        (!cs_n && !second && ca[4:0] inside {5'b11101, 5'b01101}) |-> ca[5])
        else $error("[SVA_DDR5] other burst length requested");

    C_TWO_CLOCK:    cover property (disable iff (!reset_n) second);
    C_BACK_TO_BACK: cover property (disable iff (!reset_n) second ##1 !cs_n);

endmodule
