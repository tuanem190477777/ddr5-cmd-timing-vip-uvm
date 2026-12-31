class ddr5_base_seq extends uvm_sequence #(ddr5_cmd_item);

    `uvm_object_utils(ddr5_base_seq)

    ddr5_plan plan;
    ddr5_cfg  cfg;

    function new(string name = "ddr5_base_seq");
        super.new(name);
    endfunction

    function void set_plan(ddr5_plan p);
        plan = p;
        cfg  = p.cfg;
    endfunction

    function ddr5_cmd_item make(ddr5_cmd_e cmd, int bg = 0, int ba = 0);
        ddr5_cmd_item c = ddr5_cmd_item::type_id::create("c");
        c.cmd = cmd;
        c.bg  = bg;
        c.ba  = ba;
        c.row = 16'($urandom());
        c.col = {6'($urandom()), 4'h0};
        return c;
    endfunction

    // Clock at which the command is legal and the bus is free
    function longint legal_time(ddr5_cmd_item c);
        longint t = plan.model.earliest(c);
        return (t < plan.soonest(c)) ? plan.soonest(c) : t;
    endfunction

    task send_at(ddr5_cmd_item c, longint t);
        plan.place(c, t);
        start_item(c);
        finish_item(c);
    endtask

    // Earliest legal clock plus slack
    task send(ddr5_cmd_e cmd, int bg = 0, int ba = 0, int slack = 0);
        ddr5_cmd_item c = make(cmd, bg, ba);
        send_at(c, legal_time(c) + slack);
    endtask

    // One clock too early; the checker must report exactly these rules
    task send_early(ddr5_cmd_e cmd, int bg, int ba, ddr5_rule_set_t rules);
        ddr5_cmd_item c = make(cmd, bg, ba);
        plan.expected[plan.num_cmds] = rules;
        send_at(c, plan.model.earliest(c) - 1);
    endtask

    // All banks closed and all timers expired
    task quiet();
        send(CMD_PREAB);
        send(CMD_REFAB);
        send(CMD_PREAB, .slack(50));
        send(CMD_PREAB, .slack(cfg.rfc));
    endtask

endclass
