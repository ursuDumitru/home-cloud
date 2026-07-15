# Home Cloud Project

## Static ip and ssh for the server

### 1. Configure

```bash
# Set an identifiable hostname
sudo hostnamectl set-hostname home-cloud
# reboot

# Install and start SSH
sudo apt update
sudo apt install -y openssh-server
sudo systemctl enable --now ssh
sudo systemctl status ssh --no-pager
# The status should say `active (running)`

# Configure the firewall
sudo ufw allow OpenSSH
sudo ufw enable
sudo ufw status
# You should see an SSH rule allowing port 22.
# Do not configure port forwarding for port 22 on your router.
```

### 2. Find the laptop`s network details

```bash
whoami          # username
hostname -I     # ip add
ip -br link     # Ethernet or Wi-Fi MAC address
```

Reserve the IP in your router

- Open your router`s administration page
- `http://192.168.1.1` or `http://192.168.0.1`
- Find a setting named something like:
  - DHCP reservation
  - Static lease
  - Address reservation
- Reserve the laptop`s current IP for its Ethernet or Wi-Fi MAC address.

### 3. Prevent suspension when the lid closes

```bash
# disable all sleep modes
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target

# NOTE: You can reverse this later with
sudo systemctl unmask sleep.target suspend.target hibernate.target hybrid-sleep.target
```

### 4. Verify the 1 TB SSD

```bash
findmnt -no SOURCE,FSTYPE,OPTIONS,TARGET /home/${USER}/${SSD}

# Test that your account can write to it
touch /home/${USER}/${SSD}/.write-test
rm /home/${USER}/${SSD}/.write-test

# Check whether it has a persistent mount configuration:
grep -F "/home/${USER}/${SSD}" /etc/fstab
```

### 5. Create an SSH key on your main PC

```powershell
ssh -V

# Then create a dedicated key
ssh-keygen -t ed25519 -f "$env:USERPROFILE\.ssh\home-cloud_ed25519" -C "main-pc-to-home-cloud"

# Copy the public key to Ubuntu, replacing the username and IP:
Get-Content "$env:USERPROFILE\.ssh\home-cloud_ed25519.pub" |
    ssh ${USER}@${IP-ADD-UBUNTU} "umask 077; mkdir -p ~/.ssh; cat >> ~/.ssh/authorized_keys"
# Enter the Ubuntu account password when requested.
# Test key authentication:
ssh -i "$env:USERPROFILE\.ssh\home-cloud_ed25519" ${USER}@${IP-ADD-UBUNTU}
```

### 6. Add a convenient SSH alias

- Open file `"$env:USERPROFILE\.ssh\config"`
- Add:

```txt
Host home-cloud
    HostName ${IP-ADD-UBUNTU}
    User ${USER}
    IdentityFile ~/.ssh/home-cloud_ed25519
```

- Now connecting should be as simple as: `ssh home-cloud`

### 7. Disable password-based SSH

- NOTE: Only do this after `ssh home-cloud` works with the key.

```bash
# On the Ubuntu laptop or through your SSH session:
sudo nano /etc/ssh/sshd_config.d/00-home-cloud.conf

# Enter
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AllowUsers ${USER}

# Validate and reload SSH:
sudo sshd -t
sudo systemctl reload ssh
```