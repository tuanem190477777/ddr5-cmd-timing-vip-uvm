// Second description of the DDR5 rules, used to check the checker.
// It works the other way round: each command moves the earliest legal time of
// the commands that may follow, so no history of past commands is needed.
class ddr5_ref_model extends uvm_object;

    `uvm_object_utils(ddr5_ref_model)

    ddr5_cfg cfg;

    protected bit     row_open  [NUM_BANKS];
    protected longint next_act  [NUM_BANKS];
    protected longint next_rd   [NUM_BANKS];
    protected longint next_rda  [NUM_BANKS];
    protected longint next_wr   [NUM_BANKS];
    protected longint next_pre  [NUM_BANKS];  // when a row is open
    protected longint idle_from [NUM_BANKS];  // when a refresh may start
    protected longint refsb_end [NUM_BANKS];
    protected longint next_ref;
    protected longint next_refsb;
    protected longint next_pre_cmd;
    protected longint next_any;
    protected longint window [$];             // end of the last activate windows

    function new(string name = "ddr5_ref_model");
        super.new(name);
    endfunction

    function bit is_open(int b);
        return row_open[b];
    endfunction

    protected function void later(ref longint t, input longint value);
        if (value > t)
            t = value;
    endfunction

    function bit legal_state(ddr5_cmd_item c);
        case (c.cmd)
            CMD_ACT:                            return !row_open[c.bank()];
            CMD_RD, CMD_RDA, CMD_WR, CMD_WRA:   return row_open[c.bank()];
            CMD_REFSB, CMD_REFAB: begin
                foreach (row_open[b])
                    if (c.targets(b) && row_open[b])
                        return 1'b0;
                return 1'b1;
            end
            default: return 1'b1;
        endcase
    endfunction

    function longint earliest(ddr5_cmd_item c);
        longint t = next_any;
        int     b = c.bank();
        case (c.cmd)
            CMD_ACT:          later(t, next_act[b]);
            CMD_RD:           later(t, next_rd[b]);
            CMD_RDA:          later(t, next_rda[b]);
            CMD_WR, CMD_WRA:  later(t, next_wr[b]);
            CMD_PREPB, CMD_PRESB, CMD_PREAB: begin
                later(t, next_pre_cmd);
                foreach (row_open[i])
                    if (c.targets(i)) begin
                        later(t, refsb_end[i]);
                        if (row_open[i])
                            later(t, next_pre[i]);
                    end
            end
            CMD_REFSB, CMD_REFAB: begin
                later(t, next_ref);
                if (c.cmd == CMD_REFSB)
                    later(t, next_refsb);
                foreach (idle_from[i])
                    if (c.targets(i))
                        later(t, idle_from[i]);
            end
            default: ;
        endcase
        return t;
    endfunction

    // The oldest of four activates decides when the fifth may come
    protected function void activate_window(longint now);
        window.push_back(now + cfg.faw);
        if (window.size() > 4)
            void'(window.pop_front());
        if (window.size() == 4) begin
            foreach (next_act[i])
                later(next_act[i], window[0]);
            later(next_refsb, window[0]);
        end
    endfunction

    protected function void close_by_itself(int b, longint ready);
        later(next_pre[b], ready);
        row_open[b]  = 1'b0;
        later(next_act[b], next_pre[b] + cfg.rp);
        later(idle_from[b], next_pre[b] + cfg.rp);
    endfunction

    function void issue(ddr5_cmd_item c, longint now);
        int b = c.bank();
        case (c.cmd)
            CMD_ACT: begin
                foreach (next_act[i])
                    later(next_act[i], now + ((i / NUM_BA == c.bg) ? cfg.rrd_l : cfg.rrd_s));
                later(next_act[b], now + cfg.rc);
                later(next_rd[b],  now + cfg.rcd);
                later(next_rda[b], now + cfg.rcd);
                later(next_wr[b],  now + cfg.rcd);
                later(next_pre[b], now + cfg.ras);
                later(next_refsb,  now + cfg.rrd_l);
                activate_window(now);
                row_open[b] = 1'b1;
            end
            CMD_RD, CMD_RDA: begin
                foreach (next_rd[i]) begin
                    int ccd;
                    ccd = (i / NUM_BA == c.bg) ? cfg.ccd_l : cfg.ccd_s;
                    later(next_rd[i],  now + ccd);
                    later(next_rda[i], now + ccd);
                    later(next_wr[i],  now + cfg.rtw);
                end
                later(next_pre[b], now + cfg.rtp);
                if (c.cmd == CMD_RDA)
                    close_by_itself(b, now + cfg.rtp);
            end
            CMD_WR, CMD_WRA: begin
                longint data_end;
                data_end = now + cfg.cwl + cfg.bl2;
                foreach (next_wr[i]) begin
                    bit same_bg;
                    same_bg = (i / NUM_BA == c.bg);
                    later(next_wr[i],  now + (same_bg ? cfg.ccd_l_wr : cfg.ccd_s));
                    later(next_rd[i],  data_end + (same_bg ? cfg.wtr_l : cfg.wtr_s));
                    later(next_rda[i], data_end + (same_bg ? cfg.wtr_l : cfg.wtr_s));
                end
                later(next_rda[b], data_end + cfg.wr - cfg.rtp);
                later(next_pre[b], data_end + cfg.wr);
                if (c.cmd == CMD_WRA)
                    close_by_itself(b, data_end + cfg.wr);
            end
            CMD_PREPB, CMD_PRESB, CMD_PREAB: begin
                next_pre_cmd = now + cfg.ppd;
                foreach (row_open[i])
                    if (c.targets(i)) begin
                        row_open[i] = 1'b0;
                        later(next_act[i],  now + cfg.rp);
                        later(idle_from[i], now + cfg.rp);
                    end
            end
            CMD_REFSB: begin
                foreach (next_act[i])
                    if (c.targets(i)) begin
                        refsb_end[i] = now + cfg.rfcsb;
                        later(next_act[i], now + cfg.rfcsb);
                    end
                    else
                        later(next_act[i], now + cfg.refsbrd);
                later(next_ref, now + cfg.rfcsb);
                activate_window(now);
            end
            CMD_REFAB: next_any = now + cfg.rfc;
            default: ;
        endcase
    endfunction

endclass
