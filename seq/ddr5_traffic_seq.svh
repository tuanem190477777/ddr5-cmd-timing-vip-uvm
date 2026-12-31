// Legal traffic in patterns that a controller uses.
class ddr5_traffic_seq extends ddr5_base_seq;

    `uvm_object_utils(ddr5_traffic_seq)

    function new(string name = "ddr5_traffic_seq");
        super.new(name);
    endfunction

    virtual task body();
        quiet();

        // Every bank is opened, written, read and closed
        for (int ba = 0; ba < NUM_BA; ba++) begin
            for (int bg = 0; bg < NUM_BG; bg++) send(CMD_ACT, bg, ba);
            for (int bg = 0; bg < NUM_BG; bg++) send(CMD_WR, bg, ba);
            for (int bg = 0; bg < NUM_BG; bg++) send(CMD_RD, bg, ba);
            for (int bg = 0; bg < NUM_BG; bg++) send(CMD_PREPB, bg, ba);
        end

        // Automatic precharge, then the same bank again
        for (int bg = 0; bg < NUM_BG; bg++) begin
            send(CMD_ACT, bg, 0);
            send(CMD_RDA, bg, 0);
            send(CMD_ACT, bg, 0);
            send(CMD_WRA, bg, 0);
        end

        // Precharge of a bank that is already closing must not shorten tRP
        send(CMD_ACT, 0, 3);
        send(CMD_RDA, 0, 3);
        send(CMD_PREPB, 0, 3);
        send(CMD_ACT, 0, 3);
        send(CMD_WRA, 0, 3);
        send(CMD_PREPB, 0, 3);
        send(CMD_PREPB, 0, 3);
        send(CMD_ACT, 0, 3);
        send(CMD_PREPB, 0, 3);

        // Same-bank refresh while the other banks work
        for (int ba = 0; ba < NUM_BA; ba++) begin
            int other;
            other = (ba + 1) % NUM_BA;
            send(CMD_PRESB, 0, ba);
            send(CMD_REFSB, 0, ba);
            send(CMD_ACT, 1, other);
            send(CMD_WR, 1, other);
            send(CMD_RD, 1, other);
            send(CMD_PRESB, 0, other);
        end
        quiet();

        all_pairs();
        quiet();
    endtask

    // Every two bank commands in a row: same bank, same group, other group
    task all_pairs();
        ddr5_cmd_e list [6] = '{CMD_ACT, CMD_RD, CMD_RDA, CMD_WR, CMD_WRA, CMD_PREPB};
        foreach (list[i])
            foreach (list[j])
                for (int relation = 0; relation < 3; relation++) begin
                    int bg;
                    int ba;
                    bg = (relation == 2) ? 1 : 0;
                    ba = (relation == 1) ? 1 : 0;
                    send(CMD_PREAB);
                    if (list[i] != CMD_ACT)
                        send(CMD_ACT, 0, 0);
                    if (relation != 0 && list[j] != CMD_ACT)
                        send(CMD_ACT, bg, ba);
                    send(list[i], 0, 0);
                    if (plan.model.legal_state(make(list[j], bg, ba)))
                        send(list[j], bg, ba);
                end
    endtask

endclass
