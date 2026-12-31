// Shared by the sequences and the scoreboard. It places each command on the
// time axis and notes which commands break a rule on purpose.
class ddr5_plan extends uvm_object;

    `uvm_object_utils(ddr5_plan)

    ddr5_cfg       cfg;
    ddr5_ref_model model;
    longint        now;            // last clock of the last command
    longint        last_refresh;
    int            num_cmds;

    ddr5_rule_set_t expected [int]; // command number -> exact set of broken rules
    bit             random_early [int]; // broken on purpose, rules left to the model

    function new(string name = "ddr5_plan");
        super.new(name);
    endfunction

    function void init(ddr5_cfg c);
        cfg       = c;
        model     = ddr5_ref_model::type_id::create("model");
        model.cfg = c;
        // The time axis starts at an arbitrary point; only distances matter
        now          = 0;
        last_refresh = 0;
    endfunction

    // First clock on which the bus is free for this command
    function longint soonest(ddr5_cmd_item c);
        return now + c.num_clocks();
    endfunction

    // Sets the gap of the command so that it ends at clock t
    function void place(ddr5_cmd_item c, longint t);
        if (t < soonest(c))
            `uvm_fatal("PLAN", $sformatf("%s cannot be sent at clock %0d", c.cmd.name(), t))
        c.gap = t - soonest(c);
        if (model.legal_state(c))
            model.issue(c, t);
        if (c.cmd == CMD_REFAB)
            last_refresh = t;
        now = t;
        num_cmds++;
    endfunction

endclass
