// Random commands to random banks, most of them as early as possible. A part of
// them is sent too early; the reference model decides if the checker is right.
class ddr5_random_seq extends ddr5_base_seq;

    `uvm_object_utils(ddr5_random_seq)

    int num_items     = 5000;
    int early_percent = 0;

    function new(string name = "ddr5_random_seq");
        super.new(name);
    endfunction

    function int pick_slack();
        randcase
            60: return 0;
            25: return $urandom_range(4, 1);
            14: return $urandom_range(60, 5);
            1:  return $urandom_range(600, 100);
        endcase
    endfunction

    function ddr5_cmd_item pick();
        int        bg = $urandom_range(NUM_BG - 1);
        int        ba = $urandom_range(NUM_BA - 1);
        ddr5_cmd_e cmd;
        if (plan.model.is_open(bank_of(bg, ba)))
            randcase
                30: cmd = CMD_RD;
                30: cmd = CMD_WR;
                10: cmd = CMD_RDA;
                10: cmd = CMD_WRA;
                10: cmd = CMD_PREPB;
                2:  cmd = CMD_PRESB;
            endcase
        else
            randcase
                40: cmd = CMD_ACT;
                3:  cmd = CMD_PREPB;
                2:  cmd = CMD_REFSB;
            endcase
        return make(cmd, bg, ba);
    endfunction

    task send_random(ddr5_cmd_item c);
        longint first    = plan.soonest(c);
        longint earliest = plan.model.earliest(c);
        if ($urandom_range(99) < early_percent && earliest > first) begin
            longint t = earliest - $urandom_range(6, 1);
            plan.random_early[plan.num_cmds] = 1'b1;
            send_at(c, (t < first) ? first : t);
        end
        else
            send_at(c, legal_time(c) + pick_slack());
    endtask

    virtual task body();
        quiet();
        for (int i = 0; i < num_items; i++) begin
            ddr5_cmd_item c = pick();
            if (plan.now - plan.last_refresh > cfg.refi) begin
                send_random(make(CMD_PREAB));
                send_random(make(CMD_REFAB));
            end
            // Same-bank refresh needs closed banks
            if (!plan.model.legal_state(c))
                send_random(make(CMD_PRESB, 0, c.ba));
            if (plan.model.legal_state(c))
                send_random(c);
        end
        quiet();
    endtask

endclass
