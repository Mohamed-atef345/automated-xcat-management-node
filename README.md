# Automated xCAT Management Node

This project creates an Ubuntu 22.04 xCAT management node with Vagrant and
configures it using an Ansible role. xCAT 2.18.0 is built from source to keep
the deployment automated and reproducible.

## Features

- Creates the management-node VM with Vagrant and libvirt.
- Sets the hostname to `xcatmn.cluster.local`.
- Configures `10.10.0.1/24` on the dedicated `xcatpxe` interface.
- Installs the required build and runtime packages.
- Enables passwordless SSH for the `xcatmn` user.
- Builds and initializes xCAT 2.18.0 from source.
- Configures the xCAT site and provisioning-network objects.
- Configures Apache, DNS, ISC DHCP, TFTP, xNBA, and syslinux.
- Verifies the management node with `xcatprobe`.

## Network layout

| System | Interface | Address | Purpose |
| --- | --- | --- | --- |
| Host | `br-xcat` | `10.10.0.254/24` | Host connection to the PXE network |
| VM | `eth0` | Assigned by libvirt | Internet and Vagrant access |
| VM | `xcatpxe` | `10.10.0.1/24` | xCAT provisioning network |

The PXE interface uses MAC address `52:54:00:10:00:01`. The xCAT DHCP range is
`10.10.0.100-10.10.0.150`.

## Automation workflow

1. Vagrant creates an Ubuntu 22.04 VM with 4 GB RAM and two virtual CPUs.
2. The VM receives a NAT interface and a second interface connected to the
   host's `br-xcat` bridge.
3. Vagrant creates the `xcatmn` administrator and copies the Ansible project
   into the VM.
4. `bootstrap.sh` installs Ansible and the required collection.
5. The playbook runs locally inside the VM and applies the role.
6. The role builds xCAT, initializes its database, configures the provisioning
   services, and verifies `xcatd`.

Running Ansible inside the guest keeps the deployment independent of the
Ansible version installed on the host.

## Project structure

```text
.
├── inventory.ini
├── keys/
│   └── xcatmn_ansible.pub
├── outputs/
├── playbook.yaml
├── requirements.yml
├── vagrant/
│   ├── bootstrap.sh
│   └── Vagrantfile
└── xcat_management_node/
    ├── defaults/main.yml
    ├── handlers/main.yml
    ├── tasks/
    └── vars/main.yml
```

## Role task breakdown

- `hostname.yml` configures the FQDN and `/etc/hosts` entry.
- `network.yml` creates the Netplan configuration and renames the PXE NIC.
- `packages.yml` installs build tools and runtime dependencies.
- `ssh.yml` installs the administrator's public key.
- `firewall.yml` disables UFW for the isolated provisioning lab.
- `xcat.yml` builds and initializes xCAT, installs bootloaders, creates the
  provisioning network object, and configures DNS, DHCP, HTTP, and TFTP.

The source build is pinned to xCAT `2.18.0`. A marker in `/opt/xcat-build`
prevents the lengthy compilation from running again during normal
reprovisioning.

## Important configuration

The main lab settings are stored in `xcat_management_node/vars/main.yml`:

```yaml
hostname: xcatmn.cluster.local
xcat_pxe_interface: xcatpxe
xcat_pxe_address: 10.10.0.1
xcat_pxe_prefix: 24
xcat_network_object: 10_10_0_0-255_255_255_0
xcat_dynamic_range_start: 10.10.0.100
xcat_dynamic_range_end: 10.10.0.150
xcat_version: "2.18.0"
```

The role updates an existing xCAT network object when present and creates it
when absent. Ubuntu-specific DHCP handling is included because xCAT uses
static host declarations instead of unreliable ISC OMAPI host updates on this
platform.

## Requirements

- Linux host with KVM and libvirt
- Vagrant with the `vagrant-libvirt` plugin
- A host bridge named `br-xcat`
- The private SSH key at `~/.ssh/xcatmn_ansible`

Confirm the host bridge before starting:

```bash
ip -br address show br-xcat
```

## Deployment

Start the VM and run the automated provisioning:

```bash
cd vagrant
vagrant up --provider=libvirt
```

To run the provisioning again without recreating the VM:

```bash
vagrant provision xcatmn-ansible
```

## Access

Access the VM through Vagrant:

```bash
vagrant ssh xcatmn-ansible
```

Test the Ansible-installed SSH key directly over the PXE network:

```bash
ssh -i ~/.ssh/xcatmn_ansible xcatmn@10.10.0.1
```

## Verification

Run these commands as root inside the VM:

```bash
sudo -i
ip -br -4 address
systemctl is-active xcatd apache2 bind9 isc-dhcp-server tftpd-hpa
xcatprobe xcatmn -i xcatpxe
/opt/xcat/bin/lsdef -t network -o 10_10_0_0-255_255_255_0
```

## Deployment evidence

### Successful Ansible provisioning

The playbook completed with `failed=0` and configured the xCAT network and
supporting services.

![Successful Ansible provisioning](outputs/Screenshot%20From%202026-08-03%2015-40-38.png)

### xCAT management-node validation

All management-node checks, including DHCP, DNS, TFTP, the static IP, and the
xCAT database, completed successfully.

![Successful xCAT probe](outputs/Screenshot%20From%202026-08-03%2015-41-18.png)

### Passwordless SSH

The `xcatmn` account can be accessed from the host using its private key.

![Passwordless SSH login](outputs/Screenshot%20From%202026-08-03%2015-42-29.png)

### Running Vagrant VM

The VM is running with the libvirt provider.

![Running Vagrant VM](outputs/Screenshot%20From%202026-08-03%2015-43-33.png)

## Notes and troubleshooting

- Genesis images are intentionally excluded because they are unnecessary for
  the base management node. They are required for Genesis-based discovery.
- The `libvirt_ip_command` message is a harmless Vagrant/Fog compatibility
  warning and does not affect the VM or xCAT.
- The included passwords are lab values. Use Ansible Vault and strong
  credentials outside an isolated environment.
- If Vagrant cannot attach the PXE interface, verify that `br-xcat` is active.
- If a download times out, run `vagrant provision xcatmn-ansible` again;
  completed build stages are reused.
- For service failures, inspect `journalctl -u xcatd`,
  `journalctl -u isc-dhcp-server`, and `journalctl -u tftpd-hpa`.
