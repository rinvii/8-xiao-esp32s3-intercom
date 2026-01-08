# Configuration
USER = administrator
HOST = remote-builder.local
DIR  = ~/pio
ENV  ?= seeed_xiao_esp32s3
LOG_FILE = .logs/session.log

# Colors
GREEN  := $(shell tput -Txterm setaf 2)
YELLOW := $(shell tput -Txterm setaf 3)
BLUE   := $(shell tput -Txterm setaf 4)
CYAN   := $(shell tput -Txterm setaf 6)
RESET  := $(shell tput -Txterm sgr0)

# Automatically creates the log dir and appends output to session.log
L = @mkdir -p .logs && (echo "\n--- [$(shell date +'%Y-%m-%d %H:%M:%S')] Executing: $@ ---" >> $(LOG_FILE)) && 
TEE = 2>&1 | tee -a $(LOG_FILE)
	
# Commands

# Build, flash and monitor
all: flash monitor

# Sync code to server
push:
	$(L) echo "${BLUE} [Sync] Pushing code to server...${RESET}" $(TEE)
	$(L) rsync -azh --delete \
		--exclude '.pio' \
		--exclude '.git' \
		--exclude '.venv' \
		--exclude '.vscode' \
		--exclude '__pycache__' \
		--exclude '.DS_Store' \
		./ $(USER)@$(HOST):$(DIR)/ $(TEE)

# Compile on remote server
build: push
	$(L) echo "${YELLOW} [Build] Compiling...${RESET}" $(TEE)
	$(L) ssh $(USER)@$(HOST) "cd $(DIR) && .venv/bin/pio run -e $(ENV)" $(TEE)

# Pull binaries from server
pull: build
	$(L) echo "${BLUE} [Sync] Pulling binaries...${RESET}" $(TEE)
	$(L) mkdir -p .pio/build/$(ENV) $(TEE)
	$(L) rsync -azh $(USER)@$(HOST):$(DIR)/.pio/build/$(ENV)/*.bin .pio/build/$(ENV)/ $(TEE)
	$(L) rsync -azh $(USER)@$(HOST):$(DIR)/.pio/build/$(ENV)/*.elf .pio/build/$(ENV)/ $(TEE)

# Flash firmware locally
flash: pull
	$(L) echo "${GREEN} [Flash] Burning firmware...${RESET}" $(TEE)
	$(L) esptool \
		--chip esp32s3 \
		--before default-reset --after hard-reset \
		write-flash -z --flash-mode dio --flash-size 8MB --flash-freq 80m \
		0x0 .pio/build/$(ENV)/bootloader.bin \
		0x8000 .pio/build/$(ENV)/partitions.bin \
		0x10000 .pio/build/$(ENV)/firmware.bin $(TEE)

# Open serial monitor
# Uses 'script' to capture interactive output while maintaining TTY
monitor:
	@mkdir -p .logs && (echo "\n--- [$(shell date +'%Y-%m-%d %H:%M:%S')] Starting Monitor ---" >> $(LOG_FILE))
	@echo "${CYAN} [Monitor] Starting Serial Monitor (Logging to $(LOG_FILE))...${RESET}"
	@script -aq $(LOG_FILE) pio device monitor

# Open remote menuconfig
# Uses 'script' to capture the ncurses session
menuconfig: push
	@mkdir -p .logs && (echo "\n--- [$(shell date +'%Y-%m-%d %H:%M:%S')] Opening Menuconfig ---" >> $(LOG_FILE))
	@echo "${YELLOW} [Config] Opening Menuconfig (Logging to $(LOG_FILE))...${RESET}"
	@script -aq $(LOG_FILE) ssh -t $(USER)@$(HOST) "cd $(DIR) && .venv/bin/pio run -e $(ENV) -t menuconfig"

lint: push
	$(L) echo "${YELLOW} [Check] Running Static Analysis on remote...${RESET}" $(TEE)
	$(L) ssh $(USER)@$(HOST) "cd $(DIR) && .venv/bin/pio check -e $(ENV) --fail-on-defect=high --skip-packages" $(TEE)

# Generate IntelliSense config
init:
	$(L) echo "${YELLOW} [Init] Generating Clangd map...${RESET}" $(TEE)
	$(L) pio run -t compiledb $(TEE)

# Clean build artifacts
clean:
	$(L) echo "${YELLOW} [Clean] Wiping remote build folder...${RESET}" $(TEE)
	$(L) ssh $(USER)@$(HOST) "rm -rf $(DIR)/.pio" $(TEE)
	$(L) echo "${YELLOW} [Clean] Removing local build folder...${RESET}" $(TEE)
	$(L) rm -rf .pio $(TEE)
	@echo "${GREEN} [Clean] All clear.${RESET}"

gitingest:
	uvx gitingest . -e "compile_commands.json" -e "sdkconfig*" -e ".vscode/*" -e ".pio/*" -e ".cache/*" -e ".venv/*" -e "uv.lock"

help:
	@echo "  ${GREEN}make all${RESET}        : Sync, Build, Flash, and Monitor (One-click)"
	@echo "  ${GREEN}make build${RESET}      : Compile only (Remote)"
	@echo "  ${GREEN}make lint${RESET}      : Run Static Analysis (Remote)"
	@echo "  ${GREEN}make flash${RESET}      : Flash only (Local)"
	@echo "  ${GREEN}make monitor${RESET}    : Open Serial Monitor"
	@echo "  ${GREEN}make clean${RESET}      : Clean build files"
	@echo "  ${YELLOW}Target Environment:${RESET} $(ENV)"
	@echo "  ${BLUE}Logs:${RESET}              $(LOG_FILE)"
