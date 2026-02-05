SHELL := /bin/bash

# Tools
GHDL = ghdl
GTKWAVE = gtkwave
GHDL_FLAGS = --std=08 --ieee=synopsys -fexplicit
GHDL_ELAB_FLAGS = --std=08 --ieee=synopsys -fexplicit
GHDL_RUN_FLAGS = --stop-time=10000ms

# Directories
RTL_DIR = rtl
TB_DIR = tb
SIM_DIR = sim

# Work library
WORK = work

# Auto-discover all VHDL source files
PACKAGES = $(shell find $(RTL_DIR) -name '*_pkg.vhd' 2>/dev/null)
RTL_SRCS = $(shell find $(RTL_DIR) -name '*.vhd' ! -name '*_pkg.vhd' 2>/dev/null | sort)
TB_SRCS = $(shell find $(TB_DIR) -name '*_tb.vhd' 2>/dev/null | sort)

# Extract testbench entity names (remove path and .vhd extension)
TB_ENTITIES = $(notdir $(basename $(TB_SRCS)))

# All source files in compilation order (packages first, then RTL)
ALL_RTL_SRCS = $(PACKAGES) $(RTL_SRCS)

# Colors for output 
RED = \033[0;31m
GREEN = \033[0;32m
YELLOW = \033[0;33m
BLUE = \033[0;34m
NC = \033[0m # No Color

KNOWN_TARGETS = compile compile-tb simu wave test-unit test-integration test-all check list-sources list-tests clean dis2lean help init all

# Default target
.PHONY: all
all: compile

# Create directories
$(SIM_DIR):
	@mkdir -p $(SIM_DIR)

.PHONY: init
init:
	@printf "$(BLUE)Initializing GHDL work library...$(NC)\n"
	@$(GHDL) --remove 2>/dev/null || true
	@rm -rf $(WORK) 2>/dev/null || true

# Compile GHDL in order of packages and arguments.
.PHONY: compile
compile: init $(SIM_DIR)
	@printf "$(BLUE)Compiling RTL sources...$(NC)\n"
	@if [ -n "$(filter-out $(KNOWN_TARGETS),$(MAKECMDGOALS))" ]; then \
		# Take the first "goal" after 'make compile', split by commas \
		FILES_RAW=$(filter-out $(KNOWN_TARGETS),$(MAKECMDGOALS)); \
		FILES_RAW=$${FILES_RAW//,/ }; \
		# Build full paths from basenames using auto-discovery \
		to_compile=""; \
		for f in $$FILES_RAW; do \
			full_path=$$(find $(RTL_DIR) -name "$$f.vhd" 2>/dev/null); \
			if [ -z "$$full_path" ]; then \
				printf "$(RED)✗ File $$f.vhd not found in $(RTL_DIR)$(NC)\n"; \
				exit 1; \
			else \
				to_compile="$$to_compile $$full_path"; \
			fi; \
		done; \
# 		# Compile packages first \
# 		if [ -n "$(PACKAGES)" ]; then \
# 			printf "Compiling packages first: $(PACKAGES)\n"; \
# 			if ! $(GHDL) -a $(GHDL_FLAGS) $(PACKAGES); then \
# 				printf "$(RED)✗ Package compilation failed!$(NC)\n"; exit 1; \
# 			fi; \
# 		fi; \
		# Compile the user-specified files in order \
		printf "Compiling user-specified files in order: $$to_compile\n"; \
		if ! $(GHDL) -a $(GHDL_FLAGS) $$to_compile; then \
			printf "$(RED)✗ Compilation failed!$(NC)\n"; exit 1; \
		else \
			printf "$(GREEN)✓ Compilation complete!$(NC)\n"; \
		fi; \
	else \
		# No files specified, compile all discovered sources automatically \
		if ! $(GHDL) -a $(GHDL_FLAGS) $(PACKAGES) $(RTL_SRCS); then \
			printf "$(RED)✗ Compilation failed!$(NC)\n"; exit 1; \
		else \
			printf "$(GREEN)✓ Compilation complete!$(NC)\n"; \
		fi; \
	fi


# Compile testbenches (requires RTL to be compiled first)
.PHONY: compile-tb
compile-tb: $(SIM_DIR)
	@printf "$(BLUE)Compiling testbenches...$(NC)\n"
	@if [ -n "$(filter-out $(KNOWN_TARGETS),$(MAKECMDGOALS))" ]; then \
		# User-specified TBs after 'make compile-tb', split commas \
		FILES_RAW=$(filter-out $(KNOWN_TARGETS),$(MAKECMDGOALS)); \
		FILES_RAW=$${FILES_RAW//,/ }; \
		to_compile=""; \
		for f in $$FILES_RAW; do \
			full_path=$$(find $(TB_DIR) -name "$$f.vhd" 2>/dev/null); \
			if [ -z "$$full_path" ]; then \
				printf "$(RED)✗ Testbench $$f.vhd not found in $(TB_DIR)$(NC)\n"; \
				exit 1; \
			else \
				to_compile="$$to_compile $$full_path"; \
			fi; \
		done; \
		printf "Compiling user-specified testbenches in order: $$to_compile\n"; \
		compiled=0; failed=0; \
		for src in $$to_compile; do \
			if ! $(GHDL) -a $(GHDL_FLAGS) $$src; then \
				printf "  $(RED)✗ Failed to compile $$src$(NC)\n"; \
				failed=$$((failed + 1)); \
			else \
				compiled=$$((compiled + 1)); \
			fi; \
		done; \
		if [ $$failed -eq 0 ]; then \
			printf "$(GREEN)✓ Testbench compilation complete! ($$compiled files)$(NC)\n"; \
		else \
			printf "$(RED)✗ Compilation failed: $$failed error(s)$(NC)\n"; \
			exit 1; \
		fi; \
	else \
		# No TBs specified, compile all discovered TBs automatically \
		compiled=0; failed=0; \
		for src in $(TB_SRCS); do \
			if [ -f $$src ]; then \
				printf "  $(GREEN)✓$(NC) Analyzing $$src\n"; \
				if ! $(GHDL) -a $(GHDL_FLAGS) $$src; then \
					printf "  $(RED)✗ Failed to compile $$src$(NC)\n"; \
					failed=$$((failed + 1)); \
				else \
					compiled=$$((compiled + 1)); \
				fi; \
			fi; \
		done; \
		if [ $$failed -eq 0 ]; then \
			printf "$(GREEN)✓ Testbench compilation complete! ($$compiled files)$(NC)\n"; \
		else \
			printf "$(RED)✗ Compilation failed: $$failed error(s)$(NC)\n"; \
			exit 1; \
		fi; \
	fi


# Simulate (elaborate + run, no compilation)
.PHONY: simu 
simu: $(SIM_DIR)
	@if [ -z "$(filter-out $@,$(MAKECMDGOALS))" ]; then \
		printf "$(RED)Error: No entity specified. Usage: make simu <entity>$(NC)\n"; \
		exit 1; \
	fi; \
	for entity in $(filter-out $@,$(MAKECMDGOALS)); do \
		printf "$(BLUE)Elaborating and running $$entity...$(NC)\n"; \
		if $(GHDL) -e $(GHDL_ELAB_FLAGS) $$entity >/dev/null 2>&1; then \
			$(GHDL) -r $(GHDL_ELAB_FLAGS) $$entity $(GHDL_RUN_FLAGS) --wave=$(SIM_DIR)/$$entity.ghw; \
			printf "$(GREEN)✓ Simulation complete! Waveform: $(SIM_DIR)/$$entity.ghw$(NC)\n"; \
		else \
			printf "$(RED)✗ Elaboration failed! Is the entity '$$entity' compiled?$(NC)\n"; \
			exit 1; \
		fi; \
	done



# View waveform for specific testbench
.PHONY: wave
wave:
	@if [ -z "$(filter-out $@,$(MAKECMDGOALS))" ]; then \
		printf "$(RED)Error: Please specify a testbench name\n$(NC)"; \
		printf "Example: make wave tb_alu\n"; \
		exit 1; \
	fi; \
	FILES_RAW=$(filter-out $(KNOWN_TARGETS),$(MAKECMDGOALS)); \
	for tb in $$FILES_RAW; do \
		if [ -f $(SIM_DIR)/$$tb.ghw ]; then \
			printf "$(BLUE)Opening waveform for $$tb...$(NC)\n"; \
			$(GTKWAVE) $(SIM_DIR)/$$tb.ghw & \
		else \
			printf "$(RED)Error: Waveform $(SIM_DIR)/$$tb.ghw not found.$(NC)\n"; \
			printf "Run 'make simu $$tb' first.\n"; \
		fi; \
	done


# Run all discovered unit tests
.PHONY: test-unit
test-unit:
	@printf "$(BLUE)Running all unit tests...$(NC)\n"
	@printf "\n"
	@passed=0; failed=0; \
	for tb in $(TB_ENTITIES); do \
		if echo $$tb | grep -q "_tb$$" && ! echo $$tb | grep -q "subsystem\|top"; then \
			printf "========================================\n"; \
			printf "Running $$tb...\n"; \
			printf "========================================\n"; \
			if $(GHDL) -e $(GHDL_ELAB_FLAGS) $$tb 2>&1 >/dev/null && \
			   $(GHDL) -r $(GHDL_ELAB_FLAGS) $$tb $(GHDL_RUN_FLAGS) --wave=$(SIM_DIR)/$$tb.ghw 2>&1; then \
				printf "$(GREEN)✓ $$tb PASSED$(NC)\n"; \
				passed=$$((passed + 1)); \
			else \
				printf "$(RED)✗ $$tb FAILED$(NC)\n"; \
				failed=$$((failed + 1)); \
			fi; \
			printf "\n"; \
		fi; \
	done; \
	printf "========================================\n"; \
	printf "Test Results: $(GREEN)$$passed passed$(NC), $(RED)$$failed failed$(NC)\n"; \
	printf "========================================\n"; \
	if [ $$failed -gt 0 ]; then exit 1; fi


# Run all integration tests
.PHONY: test-integration
test-integration:
	@printf "$(BLUE)Running all integration tests...$(NC)\n"
	@printf "\n"
	@passed=0; failed=0; \
	for tb in $(TB_ENTITIES); do \
		if echo $$tb | grep -q "subsystem_tb$$"; then \
			printf "========================================\n"; \
			printf "Running $$tb...\n"; \
			printf "========================================\n"; \
			if $(GHDL) -e $(GHDL_ELAB_FLAGS) $$tb 2>&1 >/dev/null && \
			   $(GHDL) -r $(GHDL_ELAB_FLAGS) $$tb $(GHDL_RUN_FLAGS) --wave=$(SIM_DIR)/$$tb.ghw 2>&1; then \
				printf "$(GREEN)✓ $$tb PASSED$(NC)\n"; \
				passed=$$((passed + 1)); \
			else \
				printf "$(RED)✗ $$tb FAILED$(NC)\n"; \
				failed=$$((failed + 1)); \
			fi; \
			printf "\n"; \
		fi; \
	done; \
	printf "========================================\n"; \
	printf "Test Results: $(GREEN)$$passed passed$(NC), $(RED)$$failed failed$(NC)\n"; \
	printf "========================================\n"; \
	if [ $$failed -gt 0 ]; then exit 1; fi


# Run all tests
.PHONY: test-all
test-all: test-unit test-integration 
	@printf "\n"
	@printf "$(GREEN)========================================\n"
	@printf "All tests completed successfully!\n"
	@printf "========================================$(NC)\n"

# Syntax check all sources
.PHONY: check
check: init
	@printf "$(BLUE)Syntax checking all RTL sources...$(NC)\n"
	@errors=0; \
	for src in $(ALL_RTL_SRCS); do \
		if [ -f $$src ]; then \
			if $(GHDL) -s $(GHDL_FLAGS) $$src 2>&1 >/dev/null; then \
				printf "  $(GREEN)✓$(NC) $$src\n"; \
			else \
				printf "  $(RED)✗$(NC) $$src\n"; \
				errors=$$((errors + 1)); \
			fi; \
		fi; \
	done; \
	if [ $$errors -eq 0 ]; then \
		printf "$(GREEN)✓ Syntax check complete! No errors found.$(NC)\n"; \
	else \
		printf "$(RED)✗ Found $$errors file(s) with syntax errors.$(NC)\n"; \
		exit 1; \
	fi

# List all discovered source files
.PHONY: list-sources
list-sources:
	@printf "$(BLUE)Discovered VHDL Sources:$(NC)\n"
	@printf "\n"
	@printf "$(YELLOW)Packages ($(words $(PACKAGES))):$(NC)\n"
	@for src in $(PACKAGES); do printf "  - $$src\n"; done
	@printf "\n"
	@printf "$(YELLOW)RTL Sources ($(words $(RTL_SRCS))):$(NC)\n"
	@for src in $(RTL_SRCS); do printf "  - $$src\n"; done
	@printf "\n"
	@printf "$(YELLOW)Testbenches ($(words $(TB_SRCS))):$(NC)\n"
	@for src in $(TB_SRCS); do printf "  - $$src\n"; done

# List all available testbenches
.PHONY: list-tests
list-tests:
	@printf "$(BLUE)Available testbenches:$(NC)\n"
	@printf "\n"
	@printf "$(YELLOW)Unit Tests:$(NC)\n"
	@for tb in $(TB_ENTITIES); do \
		if echo $$tb | grep -q "_tb$$" && ! echo $$tb | grep -q "subsystem\|top"; then \
			printf "  - $$tb\n"; \
		fi; \
	done
	@printf "\n"
	@printf "$(YELLOW)Integration Tests:$(NC)\n"
	@for tb in $(TB_ENTITIES); do \
		if echo $$tb | grep -q "subsystem_tb$$"; then \
			printf "  - $$tb\n"; \
		fi; \
	done
	@printf "\n"
	@printf "$(YELLOW)System Tests:$(NC)\n"
	@for tb in $(TB_ENTITIES); do \
		if echo $$tb | grep -q "top"; then \
			printf "  - $$tb\n"; \
		fi; \
	done
	@printf "\n"
	@printf "Usage: make simu <testbench_name>\n"
	@printf "Example: make simu alu_tb\n"

# Clean build artifacts
.PHONY: clean
clean:
	@printf "$(BLUE)Cleaning build artifacts...$(NC)\n"
	@$(GHDL) --remove 2>/dev/null || true
	@rm -rf $(WORK) *.o *.cf 2>/dev/null || true
	@rm -rf $(SIM_DIR)/*.ghw $(SIM_DIR)/*.vcd 2>/dev/null || true
	@printf "$(GREEN)✓ Clean complete!$(NC)\n"

# Deep clean (remove simulation directory)
.PHONY: distclean
distclean: clean
	@printf "$(BLUE)Removing simulation directory...$(NC)\n"
	@rm -rf $(SIM_DIR) 2>/dev/null || true
	@printf "$(GREEN)✓ Deep clean complete!$(NC)\n"

# Help target
.PHONY: help
help:
	@printf "$(BLUE)Butterfly Escape VHDL Makefile$(NC)\n"
	@printf "==============================\n"
	@printf "\n"
	@printf "$(YELLOW)Main targets:$(NC)\n"
	@printf "  make compile [a,b,c]      - Compile all or specific RTL files\n"
	@printf "  make compile-tb [tb1,tb2] - Compile all or specific testbenches\n"
	@printf "  make check                - Syntax check all RTL sources\n"
	@printf "\n"
	@printf "$(YELLOW)Testing targets:$(NC)\n"
	@printf "  make simu <tb_name>       - Elaborate & run testbench (no compile)\n"
	@printf "  make wave <tb_name>       - View waveform in GTKWave\n"
	@printf "  make test-unit            - Run all unit tests\n"
	@printf "  make test-integration     - Run all integration tests\n"
	@printf "  make test-all             - Run all tests\n"
	@printf "\n"
	@printf "$(YELLOW)Information targets:$(NC)\n"
	@printf "  make list-sources         - List all discovered VHDL files\n"
	@printf "  make list-tests           - List all available testbenches\n"
	@printf "\n"
	@printf "$(YELLOW)Cleanup targets:$(NC)\n"
	@printf "  make clean                - Remove build artifacts\n"
	@printf "  make distclean            - Remove build + simulation files\n"
	@printf "\n"
	@printf "$(YELLOW)Examples:$(NC)\n"
	@printf "  make distclean\n"
	@printf "  make compile adder,top_adder\n"
	@printf "  make compile-tb tb_top_adder\n"
	@printf "  make simu tb_top_adder\n"
	@printf "  make wave tb_top_adder\n"
	@printf "  make test-all\n"