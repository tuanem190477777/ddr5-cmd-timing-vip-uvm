// Verdict of the checker for one command.
class ddr5_result_item extends uvm_sequence_item;

    `uvm_object_utils(ddr5_result_item)

    ddr5_cmd_item   cmd;
    ddr5_rule_set_t checked;            // rules that apply to this command
    ddr5_rule_set_t violated;
    longint         margin [R_COUNT];   // clocks above the minimum, negative when violated

    function new(string name = "ddr5_result_item");
        super.new(name);
    endfunction

endclass
