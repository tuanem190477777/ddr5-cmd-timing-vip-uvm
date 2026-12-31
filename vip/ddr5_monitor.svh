class ddr5_monitor extends uvm_monitor;

    `uvm_component_utils(ddr5_monitor)

    virtual ddr5_if vif;
    uvm_analysis_port #(ddr5_cmd_item) ap;

    longint cycle;
    int     num_cmds;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual ddr5_if)::get(this, "", "vif", vif))
            `uvm_fatal("DDR5_MON", "virtual interface not set")
    endfunction

    virtual task run_phase(uvm_phase phase);
        forever begin
            next_clock();
            if (vif.mon_cb.reset_n === 1'b1 && vif.mon_cb.cs_n === 1'b0)
                collect();
        end
    endtask

    task next_clock();
        @(vif.mon_cb);
        cycle++;
    endtask

    task collect();
        ddr5_cmd_item item = ddr5_cmd_item::type_id::create("item");

        item.decode_first(vif.mon_cb.ca);
        if (item.num_clocks() == 2) begin
            next_clock();
            item.decode_second(vif.mon_cb.ca);
        end
        if (item.cmd == CMD_UNKNOWN)
            `uvm_error("DDR5_MON", $sformatf("command with CA[4:0]=%05b is not supported", vif.mon_cb.ca[4:0]))

        item.cycle = cycle;
        item.index = num_cmds++;
        `uvm_info("DDR5_MON", item.convert2string(), UVM_HIGH)
        ap.write(item);
    endtask

endclass
