typedef uvm_sequencer #(ddr5_cmd_item) ddr5_sequencer;

// Active: drives commands. Passive: only checks the commands of a real controller.
class ddr5_agent extends uvm_agent;

    `uvm_component_utils(ddr5_agent)

    ddr5_sequencer      sequencer;
    ddr5_driver         driver;
    ddr5_monitor        monitor;
    ddr5_timing_checker checker_h;
    ddr5_coverage       coverage;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        monitor   = ddr5_monitor::type_id::create("monitor", this);
        checker_h = ddr5_timing_checker::type_id::create("checker_h", this);
        coverage  = ddr5_coverage::type_id::create("coverage", this);
        if (get_is_active() == UVM_ACTIVE) begin
            sequencer = ddr5_sequencer::type_id::create("sequencer", this);
            driver    = ddr5_driver::type_id::create("driver", this);
        end
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        monitor.ap.connect(checker_h.analysis_export);
        checker_h.result_ap.connect(coverage.analysis_export);
        if (get_is_active() == UVM_ACTIVE)
            driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction

endclass
