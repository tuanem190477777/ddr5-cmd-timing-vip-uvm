class ddr5_coverage extends uvm_subscriber #(ddr5_result_item);

    `uvm_component_utils(ddr5_coverage)

    typedef enum { REL_SAME_BANK, REL_SAME_GROUP, REL_OTHER_GROUP } relation_e;

    protected ddr5_cmd_e  cmd;
    protected ddr5_cmd_e  last_cmd;
    protected bit [2:0]   last_bg;
    protected bit [1:0]   last_ba;
    protected bit         has_last;
    protected bit [2:0]   bg;
    protected bit [1:0]   ba;
    protected relation_e  relation;
    protected ddr5_rule_e rule;
    protected longint     margin;
    protected bit         violated;

    covergroup cg_cmd;
        option.per_instance = 1;
        cp_cmd: coverpoint cmd { ignore_bins unknown = {CMD_UNKNOWN}; }
        cp_bank_cmd: coverpoint cmd {
            bins act   = {CMD_ACT};
            bins rd    = {CMD_RD, CMD_RDA};
            bins wr    = {CMD_WR, CMD_WRA};
            bins prepb = {CMD_PREPB};
        }
        cp_bg: coverpoint bg;
        cp_ba: coverpoint ba;
        x_cmd_bank: cross cp_bank_cmd, cp_bg, cp_ba;
    endgroup

    // Two bank commands in a row and how their banks are related
    covergroup cg_pair;
        option.per_instance = 1;
        cp_first: coverpoint last_cmd {
            bins act = {CMD_ACT}; bins rd = {CMD_RD}; bins rda = {CMD_RDA};
            bins wr  = {CMD_WR};  bins wra = {CMD_WRA}; bins prepb = {CMD_PREPB};
        }
        cp_second: coverpoint cmd {
            bins act = {CMD_ACT}; bins rd = {CMD_RD}; bins rda = {CMD_RDA};
            bins wr  = {CMD_WR};  bins wra = {CMD_WRA}; bins prepb = {CMD_PREPB};
        }
        cp_relation: coverpoint relation;
        x_pair: cross cp_first, cp_second, cp_relation {
            // Not possible with a legal bank state
            ignore_bins act_act = binsof(cp_first.act) && binsof(cp_second.act)
                                  && binsof(cp_relation) intersect {REL_SAME_BANK};
            ignore_bins open_act = (binsof(cp_first.rd) || binsof(cp_first.wr)) && binsof(cp_second.act)
                                   && binsof(cp_relation) intersect {REL_SAME_BANK};
            ignore_bins closed_access = (binsof(cp_first.rda) || binsof(cp_first.wra) || binsof(cp_first.prepb))
                                        && (binsof(cp_second.rd) || binsof(cp_second.rda)
                                            || binsof(cp_second.wr) || binsof(cp_second.wra))
                                        && binsof(cp_relation) intersect {REL_SAME_BANK};
        }
    endgroup

    // Every minimum distance must be seen exactly at the limit and one clock below
    covergroup cg_margin;
        option.per_instance = 1;
        cp_rule: coverpoint rule {
            bins timing[] = {[R_RCD:R_REFSBRD]};
        }
        cp_margin: coverpoint margin {
            bins one_below = {-1};
            bins at_limit  = {0};
            bins above     = {[1:$]};
        }
        x_rule_margin: cross cp_rule, cp_margin;
    endgroup

    covergroup cg_state;
        option.per_instance = 1;
        cp_rule: coverpoint rule {
            bins state[] = {[R_ACT_OPEN:R_REFI]};
        }
        cp_violated: coverpoint violated;
        x_rule_violated: cross cp_rule, cp_violated;
    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_cmd    = new();
        cg_pair   = new();
        cg_margin = new();
        cg_state  = new();
    endfunction

    virtual function void write(ddr5_result_item t);
        cmd = t.cmd.cmd;
        bg  = t.cmd.bg;
        ba  = t.cmd.ba;
        cg_cmd.sample();

        for (int i = 0; i < R_COUNT; i++)
            if (t.checked[i]) begin
                rule     = ddr5_rule_e'(i);
                violated = t.violated[i];
                margin   = t.margin[i];
                if (i < FIRST_TIMING_RULE)
                    cg_state.sample();
                else
                    cg_margin.sample();
            end

        if (cmd inside {CMD_ACT, CMD_RD, CMD_RDA, CMD_WR, CMD_WRA, CMD_PREPB}) begin
            if (has_last && (t.violated[R_REFI:0] == '0)) begin
                if (bg != last_bg)
                    relation = REL_OTHER_GROUP;
                else
                    relation = (ba == last_ba) ? REL_SAME_BANK : REL_SAME_GROUP;
                cg_pair.sample();
            end
            has_last = 1'b1;
            last_cmd = cmd;
            last_bg  = bg;
            last_ba  = ba;
        end
        else
            has_last = 1'b0;
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("DDR5_COV", $sformatf("coverage: commands %.1f%%, pairs %.1f%%, margins %.1f%%, states %.1f%%",
                  cg_cmd.get_inst_coverage(), cg_pair.get_inst_coverage(),
                  cg_margin.get_inst_coverage(), cg_state.get_inst_coverage()), UVM_NONE)
    endfunction

endclass
