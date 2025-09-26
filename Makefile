SHELL := /usr/bin/env bash

.PHONY: lint test format

lint:
	pre-commit run --all-files

format:
	pre-commit run shfmt --all-files

test:
	@tests/run.sh
