// Checks bank state and minimum distances of the DDR5 commands on the bus.
// It keeps the time of past events and looks back from each new command.
// All times are the last clock of a command.
class ddr5_timing_checker extends uvm_subscriber #(ddr5_cmd_item);

    `uvm_component_utils(ddr5_timing_checker)

    localparam longint NEVER = -1_000_000_000;

    ddr5_cfg cfg;
    uvm_analysis_port #(ddr5_result_item) result_ap;

    // Per bank
    protected bit     open    [NUM_BANKS];
    protected longint t_act   [NUM_BANKS];
    protected longint t_rd    [NUM_BANKS];
    protected longint t_wr    [NUM_BANKS];
    protected longint t_pre   [NUM_BANKS];  // start of the precharge
    protected longint t_refsb [NUM_BANKS];

    // Per bank group
    protected longint t_act_bg [NUM_BG];
    protected longint t_rd_bg  [NUM_BG];
    protected longint t_wr_bg  [NUM_BG];

    // Rank
    protected longint     activates [$];    // last four ACT or REFsb
    protected longint     t_pre_cmd;
    protected longint     t_refab;
    protected longint     t_refresh;        // last complete refresh
    protected bit [NUM_BA-1:0] refsb_done;
    protected bit         started;

    protected ddr5_result_item res;
    int num_violations [R_COUNT];

    function new(string name, uvm_component parent);
        super.new(name, parent);
        result_ap = new("result_ap", this);
        clear();
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(ddr5_cfg)::get(this, "", "cfg", cfg))
            `uvm_fatal("DDR5_CHK", "configuration not set")
    endfunction

    function void clear();
        foreach (open[b]) begin
            open[b]    = 1'b0;
            t_act[b]   = NEVER;
            t_rd[b]    = NEVER;
            t_wr[b]    = NEVER;
            t_pre[b]   = NEVER;
            t_refsb[b] = NEVER;
        end
        foreach (t_act_bg[g]) begin
            t_act_bg[g] = NEVER;
            t_rd_bg[g]  = NEVER;
            t_wr_bg[g]  = NEVER;
        end
        activates.delete();
        t_pre_cmd  = NEVER;
        t_refab    = NEVER;
        refsb_done = '0;
        started    = 1'b0;
    endfunction

    virtual function void write(ddr5_cmd_item t);
        if (t.cmd == CMD_UNKNOWN)
            return;

        res = ddr5_result_item::type_id::create("res");
        res.cmd = t;

        check_refresh_gap(t);
        check_state(t);
        // A command that the bank cannot execute is reported once and ignored
        if (res.violated[R_REFI-1:0] == '0) begin
            check_timing(t);
            update(t);
        end

        report_result(t);
        result_ap.write(res);
    endfunction

    // ---- Checks ----

    protected function void distance(ddr5_rule_e r, longint since, longint min_ck);
        longint margin;
        if (since == NEVER)
            return;
        margin = res.cmd.cycle - since - min_ck;
        if (!res.checked[r] || margin < res.margin[r])
            res.margin[r] = margin;
        res.checked[r] = 1'b1;
        if (margin < 0)
            res.violated[r] = 1'b1;
    endfunction

    protected function void state_rule(ddr5_rule_e r, bit bad);
        res.checked[r] = 1'b1;
        if (bad)
            res.violated[r] = 1'b1;
    endfunction

    protected function void check_refresh_gap(ddr5_cmd_item t);
        if (!started) begin
            started   = 1'b1;
            t_refresh = t.cycle;
        end
        res.checked[R_REFI] = 1'b1;
        res.margin[R_REFI]  = cfg.ref_max_gap - (t.cycle - t_refresh);
        if (res.margin[R_REFI] < 0) begin
            res.violated[R_REFI] = 1'b1;
            t_refresh = t.cycle;  // report a missing refresh once
        end
    endfunction

    protected function void check_state(ddr5_cmd_item t);
        case (t.cmd)
            CMD_ACT:
                state_rule(R_ACT_OPEN, open[t.bank()]);
            CMD_RD, CMD_RDA, CMD_WR, CMD_WRA:
                state_rule(R_RDWR_CLOSED, !open[t.bank()]);
            CMD_REFSB, CMD_REFAB:
                foreach (open[b])
                    if (t.targets(b))
                        state_rule(R_REF_OPEN, open[b]);
            default: ;
        endcase
    endfunction

    protected function void check_timing(ddr5_cmd_item t);
        distance(R_RFC, t_refab, cfg.rfc);
        case (t.cmd)
            CMD_ACT:                        check_act(t);
            CMD_RD, CMD_RDA:                check_rd(t);
            CMD_WR, CMD_WRA:                check_wr(t);
            CMD_PREPB, CMD_PRESB, CMD_PREAB: check_pre(t);
            CMD_REFSB, CMD_REFAB:           check_ref(t);
            default: ;
        endcase
    endfunction

    protected function void check_four_activates();
        if (activates.size() == 4)
            distance(R_FAW, activates[0], cfg.faw);
    endfunction

    protected function void check_act(ddr5_cmd_item t);
        int b = t.bank();
        distance(R_RP, t_pre[b], cfg.rp);
        distance(R_RC, t_act[b], cfg.rc);
        foreach (t_act_bg[g])
            if (g == t.bg)
                distance(R_RRD_L, t_act_bg[g], cfg.rrd_l);
            else
                distance(R_RRD_S, t_act_bg[g], cfg.rrd_s);
        check_four_activates();
        foreach (t_refsb[i])
            if (i % NUM_BA == t.ba)
                distance(R_RFCSB, t_refsb[i], cfg.rfcsb);
            else
                distance(R_REFSBRD, t_refsb[i], cfg.refsbrd);
    endfunction

    protected function void check_rd(ddr5_cmd_item t);
        int b = t.bank();
        distance(R_RCD, t_act[b], cfg.rcd);
        foreach (t_rd_bg[g])
            if (g == t.bg) begin
                distance(R_CCD_L, t_rd_bg[g], cfg.ccd_l);
                distance(R_WTR_L, t_wr_bg[g], cfg.cwl + cfg.bl2 + cfg.wtr_l);
            end
            else begin
                distance(R_CCD_S, t_rd_bg[g], cfg.ccd_s);
                distance(R_WTR_S, t_wr_bg[g], cfg.cwl + cfg.bl2 + cfg.wtr_s);
            end
        // The precharge starts tRTP after RDA; write recovery must be over by then
        if (t.cmd == CMD_RDA)
            distance(R_WR, t_wr[b], cfg.cwl + cfg.bl2 + cfg.wr - cfg.rtp);
    endfunction

    protected function void check_wr(ddr5_cmd_item t);
        distance(R_RCD, t_act[t.bank()], cfg.rcd);
        foreach (t_wr_bg[g]) begin
            if (g == t.bg)
                distance(R_CCD_L_WR, t_wr_bg[g], cfg.ccd_l_wr);
            else
                distance(R_CCD_S, t_wr_bg[g], cfg.ccd_s);
            distance(R_RTW, t_rd_bg[g], cfg.rtw);
        end
    endfunction

    protected function void check_pre(ddr5_cmd_item t);
        distance(R_PPD, t_pre_cmd, cfg.ppd);
        foreach (open[b])
            if (t.targets(b)) begin
                distance(R_RFCSB, t_refsb[b], cfg.rfcsb);
                if (open[b]) begin
                    distance(R_RAS, t_act[b], cfg.ras);
                    distance(R_RTP, t_rd[b], cfg.rtp);
                    distance(R_WR, t_wr[b], cfg.cwl + cfg.bl2 + cfg.wr);
                end
            end
    endfunction

    protected function void check_ref(ddr5_cmd_item t);
        foreach (t_pre[b]) begin
            if (t.targets(b))
                distance(R_RP, t_pre[b], cfg.rp);
            distance(R_RFCSB, t_refsb[b], cfg.rfcsb);
        end
        if (t.cmd == CMD_REFSB) begin
            foreach (t_act_bg[g])
                distance(R_RRD_L, t_act_bg[g], cfg.rrd_l);
            check_four_activates();
        end
    endfunction

    // ---- State update ----

    protected function void add_activate(longint cycle);
        activates.push_back(cycle);
        if (activates.size() > 4)
            void'(activates.pop_front());
    endfunction

    // An automatic precharge waits for tRAS, tRTP and tWR
    protected function void auto_precharge(int b);
        longint start = t_act[b] + cfg.ras;
        if (t_rd[b] + cfg.rtp > start)
            start = t_rd[b] + cfg.rtp;
        if (t_wr[b] + cfg.cwl + cfg.bl2 + cfg.wr > start)
            start = t_wr[b] + cfg.cwl + cfg.bl2 + cfg.wr;
        open[b]  = 1'b0;
        t_pre[b] = start;
    endfunction

    protected function void update(ddr5_cmd_item t);
        int b = t.bank();
        case (t.cmd)
            CMD_ACT: begin
                open[b]        = 1'b1;
                t_act[b]       = t.cycle;
                t_act_bg[t.bg] = t.cycle;
                add_activate(t.cycle);
            end
            CMD_RD, CMD_RDA: begin
                t_rd[b]       = t.cycle;
                t_rd_bg[t.bg] = t.cycle;
                if (t.cmd == CMD_RDA)
                    auto_precharge(b);
            end
            CMD_WR, CMD_WRA: begin
                t_wr[b]       = t.cycle;
                t_wr_bg[t.bg] = t.cycle;
                if (t.cmd == CMD_WRA)
                    auto_precharge(b);
            end
            CMD_PREPB, CMD_PRESB, CMD_PREAB: begin
                t_pre_cmd = t.cycle;
                foreach (open[i])
                    if (t.targets(i)) begin
                        open[i] = 1'b0;
                        if (t.cycle > t_pre[i])
                            t_pre[i] = t.cycle;
                    end
            end
            CMD_REFSB: begin
                foreach (t_refsb[i])
                    if (t.targets(i))
                        t_refsb[i] = t.cycle;
                add_activate(t.cycle);
                refsb_done[t.ba] = 1'b1;
                if (refsb_done == '1) begin
                    refsb_done = '0;
                    t_refresh  = t.cycle;
                end
            end
            CMD_REFAB: begin
                t_refab    = t.cycle;
                t_refresh  = t.cycle;
                refsb_done = '0;
            end
            default: ;
        endcase
    endfunction

    protected function void report_result(ddr5_cmd_item t);
        for (int i = 0; i < R_COUNT; i++) begin
            ddr5_rule_e r;
            r = ddr5_rule_e'(i);
            if (!res.violated[i])
                continue;
            num_violations[i]++;
            if (cfg.report_errors)
                `uvm_error("DDR5_CHK", $sformatf("%s violated by %s, margin %0d clocks",
                                                 r.name(), t.convert2string(), res.margin[i]))
        end
    endfunction

endclass
