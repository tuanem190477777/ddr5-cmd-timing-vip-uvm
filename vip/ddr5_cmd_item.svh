class ddr5_cmd_item extends uvm_sequence_item;

    `uvm_object_utils(ddr5_cmd_item)

    rand ddr5_cmd_e cmd;
    rand bit [2:0]  bg;
    rand bit [1:0]  ba;
    rand bit [15:0] row;
    rand bit [9:0]  col;
    rand int        gap;  // deselect clocks before the command

    longint cycle;        // set by the monitor: last clock of the command
    int     index;        // set by the monitor: number of the command

    constraint c_known { cmd != CMD_UNKNOWN; }
    constraint c_gap   { gap >= 0; }
    constraint c_col   { col[3:0] == 4'h0; }

    function new(string name = "ddr5_cmd_item");
        super.new(name);
    endfunction

    function int num_clocks();
        return (cmd inside {CMD_ACT, CMD_RD, CMD_RDA, CMD_WR, CMD_WRA}) ? 2 : 1;
    endfunction

    function int bank();
        return bank_of(bg, ba);
    endfunction

    // 1: the command acts on bank b
    function bit targets(int b);
        case (cmd)
            CMD_PREAB, CMD_REFAB: return 1'b1;
            CMD_PRESB, CMD_REFSB: return (b % NUM_BA) == ba;
            default:              return b == bank();
        endcase
    endfunction

    // CA[13:0] while CS_n is low
    function bit [13:0] ca_first();
        case (cmd)
            CMD_ACT:          return {3'b000, bg, ba, row[3:0], 2'b00};
            CMD_RD, CMD_RDA:  return {3'b000, bg, ba, 1'b1, 5'b11101};
            CMD_WR, CMD_WRA:  return {3'b000, bg, ba, 1'b1, 5'b01101};
            CMD_PREPB:        return {3'b000, bg, ba, 1'b0, 5'b11011};
            CMD_PRESB:        return {3'b000, 1'b1, 2'b00, ba, 1'b0, 5'b01011};
            CMD_PREAB:        return {3'b000, 1'b0, 2'b00, 2'b00, 1'b0, 5'b01011};
            CMD_REFSB:        return {3'b000, 1'b1, 2'b10, ba, 1'b0, 5'b10011};
            CMD_REFAB:        return {3'b000, 1'b0, 2'b10, 2'b00, 1'b0, 5'b10011};
            default:          return '1;
        endcase
    endfunction

    // CA[13:0] in the second clock of a two-clock command
    function bit [13:0] ca_second();
        case (cmd)
            CMD_ACT: return {2'b00, row[15:4]};
            // CA10 low selects auto precharge, CA11 high selects a full write
            default: return {2'b00, 1'b1, !(cmd inside {CMD_RDA, CMD_WRA}), 2'b00, col[9:2]};
        endcase
    endfunction

    function void decode_first(bit [13:0] ca);
        bg = ca[10:8];
        ba = ca[7:6];
        casez (ca[4:0])
            5'b???00: begin cmd = CMD_ACT; row[3:0] = ca[5:2]; end
            5'b11101: cmd = CMD_RD;
            5'b01101: cmd = CMD_WR;
            5'b11011: cmd = CMD_PREPB;
            5'b01011: begin cmd = ca[10] ? CMD_PRESB : CMD_PREAB; bg = 0; end
            5'b10011: begin cmd = ca[10] ? CMD_REFSB : CMD_REFAB; bg = 0; end
            default:  cmd = CMD_UNKNOWN;
        endcase
    endfunction

    function void decode_second(bit [13:0] ca);
        if (cmd == CMD_ACT)
            row[15:4] = ca[11:0];
        else begin
            col = {ca[7:0], 2'b00};
            if (!ca[10])
                cmd = (cmd == CMD_RD) ? CMD_RDA : CMD_WRA;
        end
    endfunction

    virtual function string convert2string();
        return $sformatf("#%0d @%0d %s bg=%0d ba=%0d row=%04h col=%03h",
                         index, cycle, cmd.name(), bg, ba, row, col);
    endfunction

endclass
