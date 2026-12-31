// Commands that do not fit the state of the bank, and postponed refresh.
class ddr5_state_seq extends ddr5_base_seq;

    `uvm_object_utils(ddr5_state_seq)

    function new(string name = "ddr5_state_seq");
        super.new(name);
    endfunction

    task wrong_state(ddr5_cmd_e cmd, int bg, int ba, ddr5_rule_e rule);
        ddr5_cmd_item c = make(cmd, bg, ba);
        plan.expected[plan.num_cmds] = rule_bit(rule);
        send_at(c, plan.now + 500);
    endtask

    virtual task body();
        ddr5_cmd_item c;
        longint       start;

        quiet();
        send(CMD_ACT, 1, 2);
        wrong_state(CMD_ACT, 1, 2, R_ACT_OPEN);
        wrong_state(CMD_REFAB, 0, 0, R_REF_OPEN);
        wrong_state(CMD_REFSB, 0, 2, R_REF_OPEN);
        send(CMD_REFSB, 0, 1);  // the open bank is not a target
        wrong_state(CMD_RD, 1, 1, R_RDWR_CLOSED);
        wrong_state(CMD_WR, 2, 2, R_RDWR_CLOSED);
        send(CMD_RDA, 1, 2);
        wrong_state(CMD_RD, 1, 2, R_RDWR_CLOSED);
        send(CMD_ACT, 1, 2);
        send(CMD_WRA, 1, 2);
        wrong_state(CMD_WRA, 1, 2, R_RDWR_CLOSED);

        // Longest allowed time without refresh, then one clock more
        quiet();
        send(CMD_REFAB);
        c = make(CMD_REFAB);
        send_at(c, plan.now + cfg.ref_max_gap);
        c = make(CMD_REFAB);
        plan.expected[plan.num_cmds] = rule_bit(R_REFI);
        send_at(c, plan.now + cfg.ref_max_gap + 1);

        // One round of same-bank refresh counts as a refresh
        for (int ba = 0; ba < NUM_BA; ba++)
            send(CMD_REFSB, 0, ba);
        c = make(CMD_REFAB);
        send_at(c, plan.now + cfg.ref_max_gap);

        // An incomplete round does not
        start = plan.now;
        for (int ba = 0; ba < NUM_BA - 1; ba++)
            send(CMD_REFSB, 0, ba);
        c = make(CMD_REFAB);
        plan.expected[plan.num_cmds] = rule_bit(R_REFI);
        send_at(c, start + cfg.ref_max_gap + 1);
    endtask

endclass
