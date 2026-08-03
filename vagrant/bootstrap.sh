#!/usr/bin/env bash
set -euo pipefail

apt-get update
apt-get install -y python3-full python3-pip software-properties-common
add-apt-repository --yes --update ppa:ansible/ansible
apt-get install -y ansible
ansible-galaxy collection install -r /home/xcatmn/ansible/requirements.yml
ansible --version
ansible-playbook \
  -i /home/xcatmn/ansible/inventory.ini \
  /home/xcatmn/ansible/playbook.yaml
