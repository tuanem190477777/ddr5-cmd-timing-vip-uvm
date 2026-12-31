class ddr5_driver extends uvm_driver #(ddr5_cmd_item);

    `uvm_component_utils(ddr5_driver)

    virtual ddr5_if vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual ddr5_if)::get(this, "", "vif", vif))
            `uvm_fatal("DDR5_DRV", "virtual interface not set")
    endfunction

    virtual task run_phase(uvm_phase phase);
        vif.cs_n <= 1'b1;
        vif.ca   <= '1;
        wait (vif.reset_n === 1'b1);
        @(vif.drv_cb);
        forever begin
            seq_item_port.get_next_item(req);
            drive(req);
            seq_item_port.item_done();
        end
    endtask

    // Starts and ends right after a clock edge, so commands can be back-to-back
    task drive(ddr5_cmd_item item);
        repeat (item.gap)
            @(vif.drv_cb);

        vif.drv_cb.cs_n <= 1'b0;
        vif.drv_cb.ca   <= item.ca_first();
        @(vif.drv_cb);

        if (item.num_clocks() == 2) begin
            vif.drv_cb.cs_n <= 1'b1;
            vif.drv_cb.ca   <= item.ca_second();
            @(vif.drv_cb);
        end

        vif.drv_cb.cs_n <= 1'b1;
        vif.drv_cb.ca   <= 14'($urandom());
    endtask

endclass
