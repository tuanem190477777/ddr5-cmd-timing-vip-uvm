// Each minimum distance is tested twice: exactly at the limit, which must be
// accepted, and one clock below, which must be reported with the right rule.
class ddr5_limit_seq extends ddr5_base_seq;

    `uvm_object_utils(ddr5_limit_seq)

    protected bit early;

    function new(string name = "ddr5_limit_seq");
        super.new(name);
    endfunction

    virtual task body();
        for (int i = 0; i < 2; i++) begin
            early = i[0];
            row_rules();
            column_rules();
            precharge_rules();
            refresh_rules();
        end
        quiet();
    endtask

    // Last command of a scenario
    task final_cmd(ddr5_cmd_e cmd, int bg, int ba, ddr5_rule_set_t rules);
        if (early)
            send_early(cmd, bg, ba, rules);
        else
            send(cmd, bg, ba);
    endtask

    task open_banks();
        quiet();
        send(CMD_ACT, 0, 0);
        send(CMD_ACT, 0, 1);
        send(CMD_ACT, 1, 0);
        send(CMD_PREPB, 7, 3, 200);  // a closed bank, only to pass time
    endtask

    task row_rules();
        quiet(); send(CMD_ACT, 2, 1); final_cmd(CMD_RD, 2, 1, rule_bit(R_RCD));
        quiet(); send(CMD_ACT, 3, 2); final_cmd(CMD_WR, 3, 2, rule_bit(R_RCD));
        quiet(); send(CMD_ACT, 0, 0); final_cmd(CMD_ACT, 0, 3, rule_bit(R_RRD_L));
        quiet(); send(CMD_ACT, 0, 0); final_cmd(CMD_ACT, 5, 0, rule_bit(R_RRD_S));
        quiet(); send(CMD_ACT, 4, 0); final_cmd(CMD_PREPB, 4, 0, rule_bit(R_RAS));

        quiet();
        send(CMD_ACT, 1, 1);
        send(CMD_PREPB, 1, 1, 50);
        final_cmd(CMD_ACT, 1, 1, rule_bit(R_RP));

        // tRC equals tRAS + tRP, so tRAS is broken first to see tRC alone
        quiet();
        send(CMD_ACT, 6, 2);
        send_early(CMD_PREPB, 6, 2, rule_bit(R_RAS));
        final_cmd(CMD_ACT, 6, 2, rule_bit(R_RC));

        // tFAW equals four times tRRD_S, so tRRD_S is broken first
        quiet();
        for (int bg = 0; bg < 3; bg++)
            send(CMD_ACT, bg, 0);
        send_early(CMD_ACT, 3, 0, rule_bit(R_RRD_S));
        final_cmd(CMD_ACT, 4, 0, rule_bit(R_FAW));
    endtask

    task column_rules();
        open_banks(); send(CMD_RD, 0, 0); final_cmd(CMD_RD, 1, 0, rule_bit(R_CCD_S));
        open_banks(); send(CMD_WR, 0, 0); final_cmd(CMD_WR, 1, 0, rule_bit(R_CCD_S));
        open_banks(); send(CMD_RD, 0, 0); final_cmd(CMD_RD, 0, 1, rule_bit(R_CCD_L));
        open_banks(); send(CMD_RD, 0, 0); final_cmd(CMD_RD, 0, 0, rule_bit(R_CCD_L));
        open_banks(); send(CMD_WR, 0, 0); final_cmd(CMD_WR, 0, 1, rule_bit(R_CCD_L_WR));
        open_banks(); send(CMD_WR, 0, 0); final_cmd(CMD_WR, 0, 0, rule_bit(R_CCD_L_WR));
        open_banks(); send(CMD_RD, 0, 0); final_cmd(CMD_WR, 1, 0, rule_bit(R_RTW));
        open_banks(); send(CMD_RD, 0, 0); final_cmd(CMD_WR, 0, 0, rule_bit(R_RTW));
        open_banks(); send(CMD_WR, 0, 0); final_cmd(CMD_RD, 1, 0, rule_bit(R_WTR_S));
        open_banks(); send(CMD_WR, 0, 0); final_cmd(CMD_RD, 0, 1, rule_bit(R_WTR_L));
        open_banks(); send(CMD_WR, 0, 0); final_cmd(CMD_RDA, 0, 0, rule_bit(R_WR));
    endtask

    task precharge_rules();
        open_banks(); send(CMD_RD, 0, 0);    final_cmd(CMD_PREPB, 0, 0, rule_bit(R_RTP));
        open_banks(); send(CMD_WR, 0, 0);    final_cmd(CMD_PREPB, 0, 0, rule_bit(R_WR));
        open_banks(); send(CMD_WR, 1, 0);    final_cmd(CMD_PREAB, 0, 0, rule_bit(R_WR));
        open_banks(); send(CMD_RD, 1, 0);    final_cmd(CMD_PRESB, 0, 0, rule_bit(R_RTP));
        open_banks(); send(CMD_RDA, 0, 0);   final_cmd(CMD_ACT, 0, 0, rule_bit(R_RP));
        open_banks(); send(CMD_WRA, 0, 0);   final_cmd(CMD_ACT, 0, 0, rule_bit(R_RP));
        open_banks(); send(CMD_PREPB, 0, 0); final_cmd(CMD_PREPB, 1, 0, rule_bit(R_PPD));

        // RDA soon after ACT: the precharge waits for tRAS, so tRC decides too
        quiet();
        send(CMD_ACT, 2, 0);
        send(CMD_RDA, 2, 0);
        final_cmd(CMD_ACT, 2, 0, rule_bit(R_RP) | rule_bit(R_RC));

        // The same precharge seen from a refresh, where only tRP decides
        quiet();
        send(CMD_ACT, 2, 0);
        send(CMD_RDA, 2, 0);
        final_cmd(CMD_REFAB, 0, 0, rule_bit(R_RP));

        // A second precharge while the bank closes by itself changes nothing
        open_banks();
        send(CMD_WRA, 0, 0);
        send(CMD_PREPB, 0, 0);
        final_cmd(CMD_ACT, 0, 0, rule_bit(R_RP));
    endtask

    task refresh_rules();
        open_banks(); send(CMD_PREAB);       final_cmd(CMD_REFAB, 0, 0, rule_bit(R_RP));
        open_banks(); send(CMD_PRESB, 0, 0); final_cmd(CMD_REFSB, 0, 0, rule_bit(R_RP));
        quiet(); send(CMD_REFAB);            final_cmd(CMD_ACT, 0, 0, rule_bit(R_RFC));
        quiet(); send(CMD_REFAB);            final_cmd(CMD_PREPB, 0, 0, rule_bit(R_RFC));
        quiet(); send(CMD_REFAB);            final_cmd(CMD_REFAB, 0, 0, rule_bit(R_RFC));
        quiet(); send(CMD_REFSB, 0, 2);      final_cmd(CMD_ACT, 3, 2, rule_bit(R_RFCSB));
        quiet(); send(CMD_REFSB, 0, 2);      final_cmd(CMD_REFSB, 0, 1, rule_bit(R_RFCSB));
        quiet(); send(CMD_REFSB, 0, 2);      final_cmd(CMD_REFAB, 0, 0, rule_bit(R_RFCSB));
        quiet(); send(CMD_REFSB, 0, 2);      final_cmd(CMD_PREPB, 1, 2, rule_bit(R_RFCSB));
        quiet(); send(CMD_REFSB, 0, 2);      final_cmd(CMD_ACT, 3, 1, rule_bit(R_REFSBRD));
        quiet(); send(CMD_ACT, 0, 0);        final_cmd(CMD_REFSB, 0, 1, rule_bit(R_RRD_L));
    endtask

endclass
