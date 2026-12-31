localparam int NUM_BG    = 8;
localparam int NUM_BA    = 4;
localparam int NUM_BANKS = NUM_BG * NUM_BA;

typedef enum {
    CMD_ACT,
    CMD_RD,
    CMD_RDA,
    CMD_WR,
    CMD_WRA,
    CMD_PREPB,   // one bank
    CMD_PRESB,   // the same bank address in every bank group
    CMD_PREAB,   // all banks
    CMD_REFSB,   // the same bank address in every bank group
    CMD_REFAB,   // all banks
    CMD_UNKNOWN
} ddr5_cmd_e;

typedef enum {
    // Bank state
    R_ACT_OPEN,     // ACT to a bank with an open row
    R_RDWR_CLOSED,  // RD or WR to a bank without an open row
    R_REF_OPEN,     // refresh of a bank with an open row
    R_REFI,         // refresh postponed for too long
    // Minimum distance
    R_RCD,
    R_RP,
    R_RAS,
    R_RC,
    R_RRD_S,
    R_RRD_L,
    R_FAW,
    R_CCD_S,
    R_CCD_L,
    R_CCD_L_WR,
    R_RTW,
    R_WTR_S,
    R_WTR_L,
    R_RTP,
    R_WR,
    R_PPD,
    R_RFC,
    R_RFCSB,
    R_REFSBRD,
    R_COUNT
} ddr5_rule_e;

localparam int FIRST_TIMING_RULE = R_RCD;

typedef bit [R_COUNT-1:0] ddr5_rule_set_t;

function automatic ddr5_rule_set_t rule_bit(ddr5_rule_e r);
    ddr5_rule_set_t s = '0;
    s[r] = 1'b1;
    return s;
endfunction

function automatic string rules_to_string(ddr5_rule_set_t s);
    string text = "";
    for (int i = 0; i < R_COUNT; i++) begin
        ddr5_rule_e r;
        r = ddr5_rule_e'(i);
        if (s[i])
            text = {text, (text == "") ? "" : " ", r.name()};
    end
    return (text == "") ? "none" : text;
endfunction

function automatic int bank_of(int bg, int ba);
    return bg * NUM_BA + ba;
endfunction
