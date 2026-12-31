class ddr5_env extends uvm_env;

    `uvm_component_utils(ddr5_env)

    ddr5_agent      agent;
    ddr5_scoreboard scoreboard;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent      = ddr5_agent::type_id::create("agent", this);
        scoreboard = ddr5_scoreboard::type_id::create("scoreboard", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.checker_h.result_ap.connect(scoreboard.analysis_export);
    endfunction

endclass
