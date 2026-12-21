class router_vc_demotion_sweep_test extends router_base_test;
    `uvm_component_utils(router_vc_demotion_sweep_test)

    int unsigned n_sent;       // Packets sent so far (preloads + targets)
    int unsigned n_scenarios;  // Scenarios run
    int unsigned n_ok;         // Scenarios where every target was demoted

    function new(string name = "router_vc_demotion_sweep_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void set_default_knobs();
        num_pkts = 1;   // Target packets per scenario
        pkt_len  = -1;  // Random target length
    endfunction

    // Every legal (input port, destination) for an ADAPTIVE packet
    virtual task run_stimulus();
        if (num_pkts < 1)
            `uvm_fatal(get_type_name(), "Demotion sweep needs at least one target packet per scenario (+NPKT >= 1)")

        for (int p = 0; p < PORT_NUM; p++)
            for (int xd = 0; xd < MESH_SIZE_X; xd++)
                for (int yd = 0; yd < MESH_SIZE_Y; yd++) begin
                    port_t in = port_t'(p);

                    if (!is_legal(in, ADAPTIVE, xd, yd)) continue;

                    run_scenario(in, xd, yd);
                end
    endtask

    task run_scenario(port_t in, int xd, int yd);
        port_t       blocked[$];      // Minimal ports of the target, all of them are occupied
        string       tag;
        int unsigned demoted_before;

        minimal_ports(xd, yd, blocked);
        tag = $sformatf("%s_to_%0d_%0d", in.name(), xd, yd);

        // Occupy the ADAPTIVE VC of every minimal port with a held preload
        foreach (blocked[i]) begin
            port_t src;
            int    pxd, pyd;

            if (!preload_for(blocked[i], src, pxd, pyd))
                `uvm_fatal(get_type_name(), $sformatf("%s: no input can preload output %s", tag, blocked[i].name()))

            // Hold before the preload arrives, so its VC is never released
            env.slave_agents[blocked[i]].slave_drv.hold_vc(ADAPTIVE);

            // Master's ADAPTIVE VC must be free, otherwise the master itself sends the packet on ESCAPE
            wait (env.master_agents[src].master_drv.is_vc_allocatable[ADAPTIVE]);
            send_packets({tag, "_preload_", blocked[i].name()}, src, 1, 1, ADAPTIVE, pxd, pyd);
            n_sent++;

            // Wait until the preload has left the DUT
            wait (env.sb.n_pkts_out == n_sent);
        end

        // Every minimal port must still be occupied when the targets are sent
        #(CLK_PERIOD);
        foreach (blocked[i])
            if (!env.slave_agents[blocked[i]].slave_drv.pending_allocatable[ADAPTIVE])
                `uvm_fatal("PRELOAD_NOT_HELD", $sformatf("%s: ADAPTIVE VC of %s is not occupied before the targets",
                           tag, blocked[i].name()))

        // Send the targets: no ADAPTIVE VC is available on any minimal port
        demoted_before = env.sb.n_demoted;
        for (int i = 0; i < num_pkts; i++) begin
            wait (env.master_agents[in].master_drv.is_vc_allocatable[ADAPTIVE]);
            send_packets($sformatf("%s_target_%0d", tag, i), in, 1, pkt_len, ADAPTIVE, xd, yd);
            n_sent++;
        end
        wait (env.sb.n_pkts_out == n_sent);

        // The minimal ports must have stayed occupied until the targets left
        foreach (blocked[i])
            if (!env.slave_agents[blocked[i]].slave_drv.pending_allocatable[ADAPTIVE])
                `uvm_error("HOLD_LOST", $sformatf("%s: ADAPTIVE VC of %s was released before the targets left",
                           tag, blocked[i].name()))

        // Every target of this scenario must have been demoted by the DUT
        // (output port and data are checked by the scoreboard)
        n_scenarios++;
        if (env.sb.n_demoted - demoted_before == num_pkts) begin
            n_ok++;
            `uvm_info(get_type_name(), $sformatf("%s: %0d target(s) demoted", tag, num_pkts), UVM_LOW)
        end
        else
            `uvm_error("DEMOTION_MISSING", $sformatf("%s: expected %0d demoted, got %0d",
                       tag, num_pkts, env.sb.n_demoted - demoted_before))

        // Release the preloads and wait until everything is idle before the next scenario
        foreach (blocked[i])
            env.slave_agents[blocked[i]].slave_drv.release_vc(ADAPTIVE);
        wait_dut_idle(n_sent);
    endtask

    virtual function void check_phase(uvm_phase phase);
        super.check_phase(phase);

        if (n_scenarios == 0)
            `uvm_error("DEMOTION_SWEEP_EMPTY", "No legal scenario was found for this DUT position")
        else
            `uvm_info(get_type_name(), $sformatf("Demotion sweep at (%0d,%0d): %0d/%0d scenarios demoted, %0d packets sent",
                      dut_x, dut_y, n_ok, n_scenarios, n_sent), UVM_LOW)
    endfunction

endclass
