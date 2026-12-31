// The checker is the unit under test here. For each command on the bus its
// verdict is compared with the reference model and with the plan of the test.
class ddr5_scoreboard extends uvm_subscriber #(ddr5_result_item);

    `uvm_component_utils(ddr5_scoreboard)

    ddr5_cfg       cfg;
    ddr5_plan      plan;
    ddr5_ref_model model;

    int num_cmds;
    int num_planned;   // commands with an exact set of broken rules
    int num_early;     // random commands sent too early
    int num_legal;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(ddr5_cfg)::get(this, "", "cfg", cfg))
            `uvm_fatal("SCB", "configuration not set")
        if (!uvm_config_db #(ddr5_plan)::get(this, "", "plan", plan))
            `uvm_fatal("SCB", "plan not set")
        model     = ddr5_ref_model::type_id::create("model");
        model.cfg = cfg;
    endfunction

    virtual function void write(ddr5_result_item t);
        ddr5_rule_set_t planned = '0;
        bit             state_ok;
        bit             time_ok;
        int             n = t.cmd.index;

        num_cmds++;

        // 1. The reference model must agree that the command is legal or not
        state_ok = model.legal_state(t.cmd);
        time_ok  = !state_ok || (t.cmd.cycle >= model.earliest(t.cmd));
        if (state_ok)
            model.issue(t.cmd, t.cmd.cycle);

        if (state_ok != (t.violated[R_REFI-1:0] == '0))
            `uvm_error("SCB_STATE", $sformatf("%s: state %s, checker reports %s", t.cmd.convert2string(),
                       state_ok ? "legal" : "illegal", rules_to_string(t.violated)))
        if (time_ok != (t.violated[R_COUNT-1:FIRST_TIMING_RULE] == '0))
            `uvm_error("SCB_TIME", $sformatf("%s: time %s, checker reports %s", t.cmd.convert2string(),
                       time_ok ? "legal" : "too early", rules_to_string(t.violated)))

        // 2. The rules must be the planned ones
        if (plan.random_early.exists(n)) begin
            num_early++;
            if (time_ok)
                `uvm_error("SCB_PLAN", {t.cmd.convert2string(), ": planned too early, but it was legal"})
            return;
        end
        if (plan.expected.exists(n)) begin
            planned = plan.expected[n];
            num_planned++;
        end
        else
            num_legal++;
        if (t.violated != planned)
            `uvm_error("SCB_RULE", $sformatf("%s: expected %s, checker reports %s", t.cmd.convert2string(),
                       rules_to_string(planned), rules_to_string(t.violated)))
    endfunction

    virtual function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if (num_cmds == 0 || num_cmds != plan.num_cmds)
            `uvm_error("SCB_COUNT", $sformatf("%0d commands sent, %0d checked", plan.num_cmds, num_cmds))
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("SCB", $sformatf("%0d commands: %0d legal, %0d broke planned rules, %0d random early",
                  num_cmds, num_legal, num_planned, num_early), UVM_NONE)
    endfunction

endclass
