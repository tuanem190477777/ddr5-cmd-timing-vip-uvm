`timescale 1ns/1ps

package ddr5_seq_pkg;

    import uvm_pkg::*;
    import ddr5_pkg::*;
    import ddr5_env_pkg::*;
    `include "uvm_macros.svh"

    `include "ddr5_base_seq.svh"
    `include "ddr5_traffic_seq.svh"
    `include "ddr5_limit_seq.svh"
    `include "ddr5_state_seq.svh"
    `include "ddr5_random_seq.svh"

endpackage
