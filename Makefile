APP_NAME       ?= base-service
MAIN_PKG       ?= ./cmd/server
BIN_DIR        ?= bin
BINARY         := $(BIN_DIR)/$(APP_NAME)
COVERAGE_FILE  ?= coverage.out

GO             ?= go
GOLANGCI_LINT  ?= golangci-lint
DOCKER_COMPOSE ?= docker compose
DOCKER_IMAGE   ?= $(APP_NAME):latest
LDFLAGS        ?= -s -w

INFRA_SERVICES := mysql localstack zookeeper kafka redis

.DEFAULT_GOAL := help

.PHONY: help env run build build-linux clean \
        deps tidy fmt vet lint test test-cover check \
        docker-build docker-up docker-down docker-logs docker-ps \
        infra-up infra-down

##@ General

help: ## Show this help message
	@awk 'BEGIN {FS = ":.*##"; printf "\nUsage:\n  make \033[36m<target>\033[0m\n"} \
		/^[a-zA-Z0-9_-]+:.*?##/ { printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2 } \
		/^##@/ { printf "\n\033[1m%s\033[0m\n", substr($$0, 5) }' $(MAKEFILE_LIST)

env: ## Create .env from .env.example if it does not exist
	@if [ ! -f .env ]; then \
		cp .env.example .env; \
		echo "Created .env from .env.example"; \
	else \
		echo ".env already exists, skipping"; \
	fi

##@ Development

run: ## Run the application locally
	$(GO) run $(MAIN_PKG)

build: ## Build the binary for the current platform
	@mkdir -p $(BIN_DIR)
	$(GO) build -ldflags="$(LDFLAGS)" -o $(BINARY) $(MAIN_PKG)

build-linux: ## Build a static linux/amd64 binary
	@mkdir -p $(BIN_DIR)
	CGO_ENABLED=0 GOOS=linux GOARCH=amd64 $(GO) build -ldflags="$(LDFLAGS)" -o $(BINARY) $(MAIN_PKG)

clean: ## Remove build artifacts and coverage files
	rm -rf $(BIN_DIR) $(COVERAGE_FILE)

##@ Dependencies

deps: ## Download Go module dependencies
	$(GO) mod download

tidy: ## Tidy and verify Go modules
	$(GO) mod tidy
	$(GO) mod verify

##@ Quality & Testing

fmt: ## Format Go source files
	$(GO) fmt ./...

vet: ## Run go vet across all packages
	$(GO) vet ./...

lint: ## Run golangci-lint
	@command -v $(GOLANGCI_LINT) >/dev/null 2>&1 || { \
		echo "golangci-lint is not installed. See https://golangci-lint.run/welcome/install/"; \
		exit 1; \
	}
	$(GOLANGCI_LINT) run ./...

test: ## Run unit tests with the race detector
	$(GO) test -v -race ./...

test-cover: ## Run tests and generate coverage report
	$(GO) test -race -coverprofile=$(COVERAGE_FILE) -covermode=atomic ./...
	$(GO) tool cover -func=$(COVERAGE_FILE)

check: fmt vet lint test ## Run fmt, vet, lint, and test

##@ Docker & Local Infrastructure

docker-build: ## Build the application Docker image
	docker build -t $(DOCKER_IMAGE) .

docker-up: ## Start all Docker Compose services in detached mode
	$(DOCKER_COMPOSE) up -d --build

docker-down: ## Stop and remove all Docker Compose services
	$(DOCKER_COMPOSE) down

docker-logs: ## Follow logs from all Docker Compose services
	$(DOCKER_COMPOSE) logs -f

docker-ps: ## Show status of Docker Compose services
	$(DOCKER_COMPOSE) ps

infra-up: ## Start backing services only (mysql, localstack, zookeeper, kafka, redis)
	$(DOCKER_COMPOSE) up -d $(INFRA_SERVICES)

infra-down: ## Stop backing services
	$(DOCKER_COMPOSE) stop $(INFRA_SERVICES)
