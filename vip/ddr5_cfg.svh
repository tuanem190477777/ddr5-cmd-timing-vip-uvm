// Timing of a 16Gb x8 device with 1 KB page, in clock cycles.
class ddr5_cfg extends uvm_object;

    `uvm_object_utils(ddr5_cfg)

    int speed = 4800;  // MT/s: 4800, 5600 or 6400 ("B" speed bin)
    int tck_ps;

    int cl;
    int cwl;
    int bl2 = 8;       // clocks of a 16-beat burst
    int rcd;
    int rp;
    int ras;
    int rc;
    int rrd_s;
    int rrd_l;
    int faw;
    int ccd_s;
    int ccd_l;
    int ccd_l_wr;
    int rtw;
    int wtr_s;
    int wtr_l;
    int rtp;
    int wr;
    int ppd;
    int rfc;
    int rfcsb;
    int refsbrd;
    int refi;
    int ref_max_gap;   // up to four refresh commands may be postponed

    // 1: the checker reports each violation as a UVM error
    bit report_errors = 1'b1;

    function new(string name = "ddr5_cfg");
        super.new(name);
        set_speed(4800);
    endfunction

    // Rounding rule of the standard: 0.3 % tolerance, then round up
    function int clocks(int ps, int min_ck = 0);
        int n = ((ps * 997) / tck_ps + 1000) / 1000;
        return (n < min_ck) ? min_ck : n;
    endfunction

    function void set_speed(int mt_s);
        int wpre;
        int rpst;
        speed = mt_s;
        case (mt_s)
            4800:    begin tck_ps = 416; cl = 40; wpre = 2; rpst = 0; end
            5600:    begin tck_ps = 357; cl = 46; wpre = 3; rpst = 1; end
            6400:    begin tck_ps = 312; cl = 52; wpre = 3; rpst = 1; end
            default: `uvm_fatal("DDR5_CFG", $sformatf("speed %0d is not supported", mt_s))
        endcase
        cwl         = cl - 2;
        rcd         = clocks(16_000);
        rp          = clocks(16_000);
        ras         = clocks(32_000);
        rc          = ras + rp;
        rrd_s       = 8;
        rrd_l       = clocks(5_000, 8);
        faw         = 32;
        ccd_s       = 8;
        ccd_l       = clocks(5_000, 8);
        ccd_l_wr    = clocks(10_000, 16);
        rtw         = cl + bl2 + 2 + rpst + wpre - cwl;
        wtr_s       = clocks(2_500, 4);
        wtr_l       = clocks(10_000, 16);
        rtp         = clocks(7_500, 12);
        wr          = clocks(30_000);
        ppd         = 2;
        rfc         = clocks(295_000);
        rfcsb       = clocks(130_000);
        refsbrd     = clocks(30_000);
        refi        = 3_900_000 / tck_ps;
        ref_max_gap = 5 * refi;
    endfunction

endclass
