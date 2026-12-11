.PHONY: bootstrap install check doctor

bootstrap:
	bash bootstrap.sh
install:
	cd ansible && ansible-playbook playbooks/workstation.yml --ask-become-pass

check:
	cd ansible && ansible-playbook playbooks/workstation.yml --syntax-check
doctor:
	bash scripts/doctor.sh
