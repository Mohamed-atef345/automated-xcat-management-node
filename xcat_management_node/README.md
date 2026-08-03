# xCAT Management Node role

This role configures an Ubuntu 22.04 virtual machine as an xCAT 2.18.0
management node.

It performs the following work:

- Sets the management-node hostname.
- Configures the dedicated `xcatpxe` interface with Netplan.
- Installs xCAT build and runtime packages.
- Installs an administrative SSH public key.
- Builds xCAT from its Git source release.
- Initializes and starts `xcatd`.
- Installs xNBA and syslinux boot files.
- Configures TFTP, ISC DHCP, and DNS.
- Creates the xCAT provisioning network object.

## Requirements

- Ubuntu 22.04
- At least 4 GB RAM and 2 virtual CPUs
- Internet access while provisioning
- A second network interface connected to the PXE network
- The `ansible.posix` collection

Install the collection with:

```bash
ansible-galaxy collection install -r requirements.yml
```

## Important variables

The role variables are defined in `vars/main.yml`. The most important values
for the lab are:

```yaml
hostname: xcatmn.cluster.local
xcat_pxe_interface: xcatpxe
xcat_pxe_mac: "52:54:00:10:00:01"
xcat_pxe_address: 10.10.0.1
xcat_pxe_prefix: 24
xcat_dynamic_range_start: 10.10.0.100
xcat_dynamic_range_end: 10.10.0.150
xcat_dhcp_omapi_algorithm: hmac-sha256
xcat_version: "2.18.0"
xcat_system_username: root
xcat_system_password: cluster
```

The PXE MAC address must match the second interface configured in the
Vagrantfile. The DHCP range must not contain the management-node address.
Change `xcat_system_password` before provisioning real compute nodes. For a
non-lab environment, store it with Ansible Vault instead of plain YAML.

## Example playbook

```yaml
---
- name: Install xCAT from source
  hosts: my_local_host
  become: true
  gather_facts: true

  roles:
    - xcat_management_node
```

Run the role with:

```bash
ansible-playbook -i inventory.ini playbook.yaml
```

## Verification

After provisioning, run:

```bash
systemctl is-active xcatd
systemctl is-active isc-dhcp-server
systemctl is-active tftpd-hpa
systemctl is-active bind9
/opt/xcat/bin/lsdef -t network -o 10_10_0_0-255_255_255_0
ls -l /tftpboot/xcat
```

The services should report `active`, the provisioning network object should be displayed,
and `/tftpboot/xcat` should contain the xNBA boot files.

Genesis images are intentionally not installed. They are not required for the
base xCAT management service, but must be added later before using Genesis-based
node discovery or provisioning.
