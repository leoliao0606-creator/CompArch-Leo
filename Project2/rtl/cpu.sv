module cpu (
    input  logic        clk,
    input  logic        startup_reset,
    output logic [31:0] imem_address,
    input  logic [31:0] imem_data_out,
    output logic [31:0] dmem_address,
    output logic [31:0] dmem_data_in,
    output logic        dmem_wren,
    output logic [2:0]  funct3,
    input  logic [31:0] dmem_data_out
);

    // =========================================================================
    // 1. Pipeline & Architectural Registers (updated on posedge clk)
    // =========================================================================

    // IF stage
    logic [31:0] pc     = 32'h00001000;
    logic        halted = 1'b0;

    // Performance counters
    logic [31:0] cycle_count = 32'd0;
    logic [31:0] inst_count  = 32'd0;
    logic [31:0] stall_count = 32'd0;
    logic [31:0] flush_count = 32'd0;

    // IF/ID pipeline registers (instruction itself comes from sync imem_data_out)
    logic        id_valid       = 1'b0;
    logic [31:0] id_pc          = 32'd0;
    logic [31:0] id_pc4         = 32'd0;
    logic        id_hold_valid  = 1'b0;
    logic [31:0] id_hold_inst   = 32'd0;



    // ID/EX pipeline registers
    logic                  ex_valid      = 1'b0;
    logic [31:0]           ex_pc         = 32'd0;
    logic [31:0]           ex_pc4        = 32'd0;
    logic [4:0]            ex_rs1        = 5'd0;
    logic [4:0]            ex_rs2        = 5'd0;
    logic [31:0]           ex_rs1_val    = 32'd0;
    logic [31:0]           ex_rs2_val    = 32'd0;
    logic [31:0]           ex_imm_ext    = 32'd0;
    logic [4:0]            ex_rd         = 5'd0;
    logic [2:0]            ex_funct3     = 3'd0;
    rv32i_pkg::alu_src_a_t ex_alu_src_a  = rv32i_pkg::ALU_A_RS1;
    rv32i_pkg::alu_src_b_t ex_alu_src_b  = rv32i_pkg::ALU_B_RS2;
    logic [3:0]            ex_alu_op     = rv32i_pkg::ALU_ADD;
    logic                  ex_rf_we      = 1'b0;
    rv32i_pkg::wb_sel_t    ex_wb_sel     = rv32i_pkg::WB_ALU;
    logic                  ex_mem_we     = 1'b0;
    rv32i_pkg::pc_sel_t    ex_pc_sel     = rv32i_pkg::PC_PC4;
    logic                  ex_illegal_op = 1'b0;

    // EX/MEM pipeline registers
    logic               mem_valid      = 1'b0;
    logic [31:0]        mem_pc         = 32'd0;
    logic [31:0]        mem_pc4        = 32'd0;
    logic [31:0]        mem_alu_y      = 32'd0;
    logic [31:0]        mem_rs2_val    = 32'd0;
    logic [31:0]        mem_imm_ext    = 32'd0;
    logic [4:0]         mem_rd         = 5'd0;
    logic [2:0]         mem_funct3     = 3'd0;
    logic               mem_rf_we      = 1'b0;
    rv32i_pkg::wb_sel_t mem_wb_sel     = rv32i_pkg::WB_ALU;
    logic               mem_mem_we     = 1'b0;
    logic               mem_illegal_op = 1'b0;

    // MEM/WB pipeline registers (loaded memory word comes from sync dmem_data_out)
    logic               wb_valid      = 1'b0;
    logic [31:0]        wb_pc         = 32'd0;
    logic [31:0]        wb_pc4        = 32'd0;
    logic [31:0]        wb_alu_y      = 32'd0;
    logic [31:0]        wb_imm_ext    = 32'd0;
    logic [4:0]         wb_rd         = 5'd0;
    logic               wb_rf_we      = 1'b0;
    rv32i_pkg::wb_sel_t wb_wb_sel     = rv32i_pkg::WB_ALU;
    logic               wb_illegal_op = 1'b0;

    // =========================================================================
    // 2. IF Stage (Instruction Fetch)
    // =========================================================================
    logic [31:0] pc_plus4;

    assign pc_plus4     = pc + 32'd4;
    assign imem_address = pc;

    // =========================================================================
    // 3. ID Stage (Instruction Decode & Register Read)
    // =========================================================================
    logic [6:0] id_opcode;
    logic [4:0] id_rd;
    logic [2:0] id_funct3;
    logic [4:0] id_rs1;
    logic [4:0] id_rs2;
    logic       id_funct7_5;

    rv32i_pkg::alu_src_a_t id_alu_src_a;
    rv32i_pkg::alu_src_b_t id_alu_src_b;
    logic [3:0]            id_alu_op;
    logic                  id_rf_we;
    rv32i_pkg::wb_sel_t    id_wb_sel;
    logic                  id_mem_we;
    rv32i_pkg::pc_sel_t    id_pc_sel;
    logic [2:0]            id_imm_src;
    logic                  id_illegal_op;

    logic [31:0] id_rs1_val;
    logic [31:0] id_rs2_val;
    logic [31:0] id_imm_ext;

    // Declared here so u_rf write port can reference WB-stage signals
    logic [31:0] wb_data;
    logic        rf_wen;

    logic [31:0] id_inst;
    logic        id_uses_rs1;
    logic        id_uses_rs2;
    logic        load_use_stall;

    assign id_inst         = id_hold_valid ? id_hold_inst : imem_data_out;
    assign id_opcode       = id_inst[6:0];
    assign id_rd           = id_inst[11:7];
    assign id_funct3       = id_inst[14:12];
    assign id_rs1          = id_inst[19:15];
    assign id_rs2          = id_inst[24:20];
    assign id_funct7_5     = id_inst[30];
    assign id_uses_rs1     = (id_opcode != rv32i_pkg::OP_LUI)   &&
                             (id_opcode != rv32i_pkg::OP_AUIPC) &&
                             (id_opcode != rv32i_pkg::OP_JAL)   &&
                             (id_opcode != rv32i_pkg::OP_FENCE);
    assign id_uses_rs2     = (id_opcode == rv32i_pkg::OP_R_TYPE) ||
                             (id_opcode == rv32i_pkg::OP_STORE)  ||
                             (id_opcode == rv32i_pkg::OP_BRANCH);
    assign load_use_stall  = id_valid && ex_valid &&
                             (ex_wb_sel == rv32i_pkg::WB_MEM) && (ex_rd != 5'd0) &&
                             ((id_uses_rs1 && (ex_rd == id_rs1)) ||
                              (id_uses_rs2 && (ex_rd == id_rs2)));

    control u_ctrl (
        .opcode     (id_opcode),
        .funct3     (id_funct3),
        .funct7_5   (id_funct7_5),
        .alu_src_a  (id_alu_src_a),
        .alu_src_b  (id_alu_src_b),
        .alu_op     (id_alu_op),
        .rf_we      (id_rf_we),
        .wb_sel     (id_wb_sel),
        .mem_we     (id_mem_we),
        .pc_sel     (id_pc_sel),
        .imm_src    (id_imm_src),
        .illegal_op (id_illegal_op)
    );

    regfile u_rf (
        .clk (clk),
        .we  (rf_wen),
        .rs1 (id_rs1),
        .rs2 (id_rs2),
        .rd  (wb_rd),
        .wd  (wb_data),
        .rd1 (id_rs1_val),
        .rd2 (id_rs2_val)
    );

    imm_gen u_imm (
        .inst    (id_inst),
        .imm_src (id_imm_src),
        .imm_ext (id_imm_ext)
    );

    // =========================================================================
    // 4. EX Stage (Execute)
    // =========================================================================
    logic [31:0] ex_alu_a;
    logic [31:0] ex_alu_b;
    logic [31:0] ex_alu_y;
    logic        ex_br_taken;
    logic [31:0] ex_fwd_rs1;
    logic [31:0] ex_fwd_rs2;
    logic [31:0] mem_fwd_data;

    always_comb begin
        if (mem_valid && mem_rf_we && (mem_rd != 5'd0) && (mem_rd == ex_rs1))
            ex_fwd_rs1 = mem_fwd_data;
        else if (wb_valid && wb_rf_we && (wb_rd != 5'd0) && (wb_rd == ex_rs1))
            ex_fwd_rs1 = wb_data;
        else
            ex_fwd_rs1 = ex_rs1_val;

        if (mem_valid && mem_rf_we && (mem_rd != 5'd0) && (mem_rd == ex_rs2))
            ex_fwd_rs2 = mem_fwd_data;
        else if (wb_valid && wb_rf_we && (wb_rd != 5'd0) && (wb_rd == ex_rs2))
            ex_fwd_rs2 = wb_data;
        else
            ex_fwd_rs2 = ex_rs2_val;
    end

    assign ex_alu_a = (ex_alu_src_a == rv32i_pkg::ALU_A_PC)  ? ex_pc      : ex_fwd_rs1;
    assign ex_alu_b = (ex_alu_src_b == rv32i_pkg::ALU_B_IMM) ? ex_imm_ext : ex_fwd_rs2;

    alu u_alu (
        .a  (ex_alu_a),
        .b  (ex_alu_b),
        .op (ex_alu_op),
        .y  (ex_alu_y)
    );

    branch_cmp u_cmp (
        .a        (ex_fwd_rs1),
        .b        (ex_fwd_rs2),
        .br_type  (ex_funct3),
        .br_taken (ex_br_taken)
    );

    logic        ex_redirect;
    logic [31:0] ex_target_pc;

    always_comb begin
        ex_redirect  = 1'b0;
        ex_target_pc = 32'd0;

        if (ex_valid) begin
            case (ex_pc_sel)
                rv32i_pkg::PC_BRANCH: begin
                    ex_redirect  = ex_br_taken;
                    ex_target_pc = ex_pc + ex_imm_ext;
                end
                rv32i_pkg::PC_JAL: begin
                    ex_redirect  = 1'b1;
                    ex_target_pc = ex_pc + ex_imm_ext;
                end
                rv32i_pkg::PC_JALR: begin
                    ex_redirect  = 1'b1;
                    ex_target_pc = ex_alu_y & 32'hFFFFFFFE;
                end
                default: begin
                    ex_redirect  = 1'b0;
                end
            endcase
        end
    end

    // =========================================================================
    // 5. MEM Stage (Data Memory Access)
    // =========================================================================
    assign dmem_address = mem_alu_y;
    assign dmem_data_in = mem_rs2_val;
    assign funct3       = mem_funct3;
    assign dmem_wren    = !startup_reset && !halted && mem_valid && mem_mem_we;

    always_comb begin
        case (mem_wb_sel)
            rv32i_pkg::WB_IMM: mem_fwd_data = mem_imm_ext;
            rv32i_pkg::WB_PC4: mem_fwd_data = mem_pc4;
            default:           mem_fwd_data = mem_alu_y;
        endcase
    end

    // =========================================================================
    // 6. WB Stage (Write Back)
    // =========================================================================
    always_comb begin
        case (wb_wb_sel)
            rv32i_pkg::WB_ALU: wb_data = wb_alu_y;
            rv32i_pkg::WB_MEM: wb_data = dmem_data_out;
            rv32i_pkg::WB_PC4: wb_data = wb_pc4;
            rv32i_pkg::WB_IMM: wb_data = wb_imm_ext;
            default:           wb_data = wb_alu_y;
        endcase
    end

    assign rf_wen = !startup_reset && !halted && wb_valid && wb_rf_we;

    // =========================================================================
    // 7. Sequential Pipeline Register Updates
    // =========================================================================
    always_ff @(posedge clk) begin
        if (startup_reset) begin
            pc     <= 32'h00001000;
            halted <= 1'b0;

            cycle_count   <= 32'd0;
            inst_count    <= 32'd0;
            stall_count   <= 32'd0;
            flush_count   <= 32'd0;

            id_valid      <= 1'b0;
            id_pc         <= 32'd0;
            id_pc4        <= 32'd0;
            id_hold_valid <= 1'b0;
            id_hold_inst  <= 32'd0;

            ex_valid      <= 1'b0;
            ex_pc         <= 32'd0;
            ex_pc4        <= 32'd0;
            ex_rs1        <= 5'd0;
            ex_rs2        <= 5'd0;
            ex_rs1_val    <= 32'd0;
            ex_rs2_val    <= 32'd0;
            ex_imm_ext    <= 32'd0;
            ex_rd         <= 5'd0;
            ex_funct3     <= 3'd0;
            ex_alu_src_a  <= rv32i_pkg::ALU_A_RS1;
            ex_alu_src_b  <= rv32i_pkg::ALU_B_RS2;
            ex_alu_op     <= rv32i_pkg::ALU_ADD;
            ex_rf_we      <= 1'b0;
            ex_wb_sel     <= rv32i_pkg::WB_ALU;
            ex_mem_we     <= 1'b0;
            ex_pc_sel     <= rv32i_pkg::PC_PC4;
            ex_illegal_op <= 1'b0;

            mem_valid      <= 1'b0;
            mem_pc         <= 32'd0;
            mem_pc4        <= 32'd0;
            mem_alu_y      <= 32'd0;
            mem_rs2_val    <= 32'd0;
            mem_imm_ext    <= 32'd0;
            mem_rd         <= 5'd0;
            mem_funct3     <= 3'd0;
            mem_rf_we      <= 1'b0;
            mem_wb_sel     <= rv32i_pkg::WB_ALU;
            mem_mem_we     <= 1'b0;
            mem_illegal_op <= 1'b0;

            wb_valid      <= 1'b0;
            wb_pc         <= 32'd0;
            wb_pc4        <= 32'd0;
            wb_alu_y      <= 32'd0;
            wb_imm_ext    <= 32'd0;
            wb_rd         <= 5'd0;
            wb_rf_we      <= 1'b0;
            wb_wb_sel     <= rv32i_pkg::WB_ALU;
            wb_illegal_op <= 1'b0;
        end else if (!halted) begin
            if (wb_valid && wb_illegal_op) begin
                halted <= 1'b1;
            end else begin
                if (ex_redirect) begin
                    pc            <= ex_target_pc;
                    id_valid      <= 1'b0;
                    id_hold_valid <= 1'b0;

                    ex_valid      <= 1'b0;
                    ex_rf_we      <= 1'b0;
                    ex_mem_we     <= 1'b0;
                    ex_illegal_op <= 1'b0;
                end else if (load_use_stall) begin
                    id_hold_valid <= 1'b1;
                    id_hold_inst  <= id_inst;
                    ex_valid      <= 1'b0;
                    ex_rf_we      <= 1'b0;
                    ex_mem_we     <= 1'b0;
                    ex_illegal_op <= 1'b0;
                end else begin
                    // IF -> ID
                    pc            <= pc_plus4;
                    id_valid      <= 1'b1;
                    id_pc         <= pc;
                    id_pc4        <= pc_plus4;
                    id_hold_valid <= 1'b0;

                    // ID -> EX
                    ex_valid      <= id_valid;
                    ex_pc         <= id_pc;
                    ex_pc4        <= id_pc4;
                    ex_rs1        <= id_rs1;
                    ex_rs2        <= id_rs2;
                    ex_rs1_val    <= id_rs1_val;
                    ex_rs2_val    <= id_rs2_val;
                    ex_imm_ext    <= id_imm_ext;
                    ex_rd         <= id_rd;
                    ex_funct3     <= id_funct3;
                    ex_alu_src_a  <= id_alu_src_a;
                    ex_alu_src_b  <= id_alu_src_b;
                    ex_alu_op     <= id_alu_op;
                    ex_rf_we      <= id_valid && id_rf_we;
                    ex_wb_sel     <= id_wb_sel;
                    ex_mem_we     <= id_valid && id_mem_we;
                    ex_pc_sel     <= id_pc_sel;
                    ex_illegal_op <= id_valid && id_illegal_op;
                end

                // EX -> MEM
                mem_valid      <= ex_valid;
                mem_pc         <= ex_pc;
                mem_pc4        <= ex_pc4;
                mem_alu_y      <= ex_alu_y;
                mem_rs2_val    <= ex_fwd_rs2;
                mem_imm_ext    <= ex_imm_ext;
                mem_rd         <= ex_rd;
                mem_funct3     <= ex_funct3;
                mem_rf_we      <= ex_rf_we;
                mem_wb_sel     <= ex_wb_sel;
                mem_mem_we     <= ex_mem_we;
                mem_illegal_op <= ex_illegal_op;

                // MEM -> WB
                wb_valid      <= mem_valid;
                wb_pc         <= mem_pc;
                wb_pc4        <= mem_pc4;
                wb_alu_y      <= mem_alu_y;
                wb_imm_ext    <= mem_imm_ext;
                wb_rd         <= mem_rd;
                wb_rf_we      <= mem_rf_we;
                wb_wb_sel     <= mem_wb_sel;
                wb_illegal_op <= mem_illegal_op;

                cycle_count   <= cycle_count + 32'd1;
                if (wb_valid && !wb_illegal_op)
                    inst_count <= inst_count + 32'd1;
                if (ex_redirect)
                    flush_count <= flush_count + 32'd1;
                else if (load_use_stall)
                    stall_count <= stall_count + 32'd1;
            end
        end
    end

endmodule
