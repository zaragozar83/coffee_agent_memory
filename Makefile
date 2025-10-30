# VARIABLES
SHELL := /bin/bash
ROOT_DIR := $(shell dirname $(realpath $(firstword $(MAKEFILE_LIST))))

# INSTALL DEPENDENCIES
install:
	python3 -m venv .venv ; \
	source .venv/bin/activate ; \
	pip install -r requirements.txt

install-dev:
	python3 -m venv .venv ; \
	source .venv/bin/activate ; \
	pip install -r requirements-dev.txt

# FORMAT CODE
format:
	cd ${ROOT_DIR}/src; isort .; black .;
	cd ${ROOT_DIR}/tests; isort .; black .;

# RUN THE APPLICATION LOCALLY
run:
	source .venv/bin/activate ; \
	uvicorn main:app --port 8080 --reload

# TEST
test-unit:
	pytest --verbose --color=yes tests/unit

test-coverage:
	coverage run -m pytest --verbose --color=yes tests/unit
	coverage report -m