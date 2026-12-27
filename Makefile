# RISC-V CPU Makefile (Verilator)
#
# Usage: make sim TB=alu
#        make run PROGRAM=programs/t05_sum_array.mem
#        make test

SRC = $(wildcard rtl/*.sv)
TB ?= top
TOP = tb_$(TB)
PROGRAM ?= program.mem

# Unused bits on ports (addr[1:0], funct7, etc.) are expected, so that warning is off
VFLAGS = --binary --timing --trace -Wall -Wno-UNUSEDSIGNAL -j 0

BUILD = obj_dir/$(TOP)

# Only tb_top and tb_run have a MEMFILE parameter
# The program is baked in at compile time, so each one gets its own build folder or a stale build gets reused
ifneq ($(filter $(TB),top run),)
MEMFILE_FLAG = -GMEMFILE='"$(PROGRAM)"'
BUILD = obj_dir/$(TOP)_$(basename $(notdir $(PROGRAM)))
endif

TBS = alu regfile imm_gen control muldiv dmem imem top

.PHONY: help sim run test wave lint clean

help:
	@echo "make sim TB=<block>      build and run tb/tb_<block>.sv (default: top)"
	@echo "make run PROGRAM=<file>  run a program on the CPU and print the registers"
	@echo "make test                run every unit testbench"
	@echo "make wave                open waves.vcd in Surfer"
	@echo "make lint                lint rtl/"
	@echo "make clean               remove build output"

sim:
	@mkdir -p $(BUILD)
	verilator $(VFLAGS) --top-module $(TOP) --Mdir $(BUILD) $(MEMFILE_FLAG) $(SRC) tb/$(TOP).sv
	./$(BUILD)/V$(TOP)

run:
	$(MAKE) sim TB=run PROGRAM=$(PROGRAM)

# Stops at the first testbench that fails
test:
	@mkdir -p obj_dir
	@for t in $(TBS); do \
		echo "== tb_$$t"; \
		$(MAKE) -s sim TB=$$t > obj_dir/tb_$$t.log 2>&1 || { cat obj_dir/tb_$$t.log; exit 1; }; \
		grep -E "^(PASS|FAIL)" obj_dir/tb_$$t.log; \
		grep -q "^PASS" obj_dir/tb_$$t.log || exit 1; \
	done

wave:
	surfer waves.vcd &

lint:
	verilator --lint-only --timing -Wall -Wno-UNUSEDSIGNAL --top-module riscv_top $(SRC)

clean:
	rm -rf obj_dir waves.vcd
