.DEFAULT_GOAL := help

.PHONY: bootstrap install check doctor update help

bootstrap:
	bash bootstrap.sh

install:
	cd ansible && ansible-playbook playbooks/workstation.yml --ask-become-pass

check:
	cd ansible && ansible-playbook playbooks/workstation.yml --syntax-check
	cd ansible && ansible-playbook playbooks/maintenance.yml --syntax-check

doctor:
	bash scripts/doctor.sh

update:
	cd ansible && ansible-playbook playbooks/maintenance.yml --ask-become-pass

help:
	@echo "AI Workstation"
	@echo ""
	@echo "make bootstrap  - Install prerequisites"
	@echo "make install    - Provision workstation"
	@echo "make check      - Validate Ansible playbooks"
	@echo "make doctor     - Check workstation health"
	@echo "make update     - Update system packages"
	@echo "make help       - Display available commands"
	@echo "make trust-windows - Import local CA into Windows"
	@echo "make headlamp-token - Generate Headlamp login token"

.PHONY: trust-windows

trust-windows:
	bash scripts/trust-windows.sh

.PHONY: headlamp-token

headlamp-token:
	@kubectl create token workstation-admin \
		--namespace headlamp --duration=1h
