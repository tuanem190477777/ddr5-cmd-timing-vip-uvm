class ddr5_base_test extends uvm_test;

    `uvm_component_utils(ddr5_base_test)

    ddr5_env  env;
    ddr5_cfg  cfg;
    ddr5_plan plan;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        int speed;
        super.build_phase(phase);
        if (!$value$plusargs("SPEED=%d", speed))
            speed = 4800;
        cfg = ddr5_cfg::type_id::create("cfg");
        cfg.set_speed(speed);
        cfg.report_errors = 1'b0;  // broken rules are expected, the scoreboard decides
        plan = ddr5_plan::type_id::create("plan");
        plan.init(cfg);
        uvm_config_db #(ddr5_cfg)::set(this, "*", "cfg", cfg);
        uvm_config_db #(ddr5_plan)::set(this, "*", "plan", plan);
        env = ddr5_env::type_id::create("env", this);
        uvm_root::get().set_timeout(100ms);
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        run_sequences();
        #100ns;
        phase.drop_objection(this);
    endtask

    virtual task run_sequences();
    endtask

    task run_seq(ddr5_base_seq seq);
        `uvm_info("TEST", {"start ", seq.get_name()}, UVM_LOW)
        seq.set_plan(plan);
        seq.start(env.agent.sequencer);
    endtask

    task run_traffic();
        ddr5_traffic_seq seq = ddr5_traffic_seq::type_id::create("traffic_seq");
        run_seq(seq);
    endtask

    task run_limit();
        ddr5_limit_seq seq = ddr5_limit_seq::type_id::create("limit_seq");
        run_seq(seq);
    endtask

    task run_state();
        ddr5_state_seq seq = ddr5_state_seq::type_id::create("state_seq");
        run_seq(seq);
    endtask

    task run_random(int early_percent);
        ddr5_random_seq seq = ddr5_random_seq::type_id::create("random_seq");
        void'($value$plusargs("NUM_ITEMS=%d", seq.num_items));
        seq.early_percent = early_percent;
        run_seq(seq);
    endtask

    virtual function void report_phase(uvm_phase phase);
        uvm_report_server server = uvm_report_server::get_server();
        super.report_phase(phase);
        if (server.get_severity_count(UVM_ERROR) + server.get_severity_count(UVM_FATAL) == 0)
            `uvm_info("TEST", $sformatf("TEST PASSED (DDR5-%0d)", cfg.speed), UVM_NONE)
        else
            `uvm_info("TEST", $sformatf("TEST FAILED (DDR5-%0d)", cfg.speed), UVM_NONE)
    endfunction

endclass
