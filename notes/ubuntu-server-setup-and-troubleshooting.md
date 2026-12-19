# Ubuntu Server Setup and Fixing Common Problems

This guide explains how to set up an Ubuntu server and connect to it
from a Windows computer.

**Computer names used in this guide** - **Kabali:** The Windows computer
you work on. - **Kala:** The Ubuntu server.

Replace example names such as `<SERVER-IP>` and `<UBUNTU-USER>` with
your actual details.

## 1. Install Ubuntu

1.  Download the Ubuntu Server 24.04 LTS installer from the official
    Ubuntu website.
2.  Make a bootable USB drive.
3.  Start the server using the USB drive.
4.  Follow the installer. Choose the correct disk carefully: installing
    Ubuntu can erase everything on that disk.
5.  Set the server name, username, password and network connection.
    Choose the option to install OpenSSH if the installer shows it.
6.  Finish the installation and restart the server.

After logging in on the server, install updates:

``` bash
sudo apt update
sudo apt upgrade -y
```

**Check:** The server starts and you can log in.

## 2. Find both computer addresses

**On Kala (Ubuntu):**

``` bash
hostname -I
```

Write down Kala's IPv4 address, for example `192.168.1.7`.

**On Kabali (Windows PowerShell):**

``` powershell
ipconfig
```

Find `IPv4 Address` under the Ethernet or Wi-Fi connection you are
using. Write it down, for example `192.168.1.9`.

Do not use the WSL or Hyper-V virtual network address. Use Kabali's
normal home or office network address.

## 3. Set up SSH on Kala

SSH lets Kabali connect to Kala using the network.

**On Kala:**

``` bash
sudo apt update
sudo apt install -y openssh-server
sudo systemctl enable --now ssh
sudo systemctl status ssh --no-pager
```

**Check:** The status should say `active (running)`.

If SSH is not running, try:

``` bash
sudo systemctl enable --now ssh
```

If Ubuntu says the SSH service cannot be found, install it using the
commands above.

## 4. Let Kabali connect using an SSH key

An SSH key is a safer way for Kabali to prove that it is allowed to
connect to Kala.

**On Kabali (PowerShell):**

If you do not already have an SSH key, create one:

``` powershell
ssh-keygen -t ed25519
```

Press Enter to use the suggested file location. You can set a passphrase
to protect the key. Never share the private key file.

Show the public key:

``` powershell
Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub"
```

Add the full public-key line to the Ubuntu user's
`~/.ssh/authorized_keys` file using a trusted method.

**On Kala:**

``` bash
mkdir -p ~/.ssh
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys
chown -R "$USER":"$USER" ~/.ssh
```

**On Kabali:** Try to connect:

``` powershell
ssh <UBUNTU-USER>@<SERVER-IP>
```

**Check:** You should reach Kala's Ubuntu command prompt. If it does not
work, use the problem-solving table in Section 7.

## 5. Set up the firewall

The firewall helps control which computers can connect to Kala.

**Important:** The rule must allow Kabali's address. Do not enter Kala's
own address as the allowed source.

**On Kala:** First look at the current rules:

``` bash
sudo ufw status numbered
```

Allow Kabali to connect to SSH. Replace the example address with
Kabali's real IPv4 address:

``` bash
sudo ufw allow from <KABALI-IP> to any port 22 proto tcp
```

Check the rules again:

``` bash
sudo ufw status numbered
```

If the firewall is not active, turn it on only after confirming the SSH
allow rule is present:

``` bash
sudo ufw enable
sudo ufw status verbose
```

Keep the server's monitor and keyboard available while testing.

**On Kabali (PowerShell):**

``` powershell
Test-NetConnection <SERVER-IP> -Port 22
```

**Check:** `TcpTestSucceeded` should show `True`. Then try:

``` powershell
ssh <UBUNTU-USER>@<SERVER-IP>
```

When the new connection works, you can remove an old, incorrect firewall
rule:

``` bash
sudo ufw status numbered
sudo ufw delete <RULE-NUMBER>
```

Use the current rule number shown by the command. The numbers can change
after you remove a rule.

## 6. Stop password-only SSH sign-in (do this last)

When Kabali connects using its SSH key, Kala can be set to stop
accepting SSH sign-ins that use only an account password. This helps
protect the server.

**Do this only after key sign-in works in a second, new PowerShell
window. Keep your current connection open.**

**On Kala:**

``` bash
sudoedit /etc/ssh/sshd_config
```

Find these settings. Add them if they are missing, or change their
values:

``` text
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
```

Save and close the file. Check that the settings are valid:

``` bash
sudo sshd -t
```

If the command shows an error, do not reload SSH. Correct the error
first.

If there is no error, reload SSH:

``` bash
sudo systemctl reload ssh
```

Now open a fresh PowerShell window on Kabali and test the SSH key
connection again.

**Check:** Key sign-in still works. If it does not, use the server's
local monitor and keyboard to correct the SSH settings. Do not close
your working connection until the new test succeeds.

## 7. Fix common problems

  ------------------------------------------------------------------------------------------------------------------
  What you see                      Check                                       What to do
  --------------------------------- ------------------------------------------- ------------------------------------
  `Connection timed out`            On Kala: `hostname -I` and                  Check that the server address is
                                    `sudo ufw status numbered`                  correct and the firewall allows
                                                                                Kabali's address on port 22. Check
                                                                                that both computers are on the same
                                                                                network.

  `Connection refused`              On Kala:                                    Start SSH with
                                    `sudo systemctl status ssh --no-pager`      `sudo systemctl enable --now ssh`.

  `Permission denied (publickey)`   On Kala: `ls -ld ~/.ssh` and                Check that the public key is in the
                                    `ls -l ~/.ssh/authorized_keys`              correct Ubuntu user's file and that
                                                                                the permissions in Section 4 are
                                                                                set.

  Kala's address has changed        On Kala: `hostname -I`                      Use the new address to connect. Ask
                                                                                the router to reserve an address for
                                                                                Kala so it stays the same.

  SSH works on Kala but not from    On Kabali:                                  Check the firewall rule, both
  Kabali                            `Test-NetConnection <SERVER-IP> -Port 22`   network addresses and the network
                                                                                cable or Wi-Fi connection.

  SSH will not start                On Kala:                                    Read the error shown. Check the SSH
                                    `sudo journalctl -u ssh -n 50 --no-pager`   settings with `sudo sshd -t` before
                                                                                restarting the service.
  ------------------------------------------------------------------------------------------------------------------

More network checks:

**On Kala:**

``` bash
ip -br address
ip route
```

**On Kabali (PowerShell):**

``` powershell
ipconfig
ping <SERVER-IP>
Test-NetConnection <SERVER-IP> -Port 22
```

A ping can fail even when SSH works, because some networks block ping.
Use `Test-NetConnection` to check the SSH port.

## 8. Final check

-   [ ] Ubuntu starts and you can log in on the server.
-   [ ] You know Kabali's and Kala's network addresses.
-   [ ] SSH is running on Kala.
-   [ ] Kabali can connect to Kala using its SSH key.
-   [ ] The firewall allows SSH from Kabali's correct address.
-   [ ] Password-based SSH sign-in is turned off only after key sign-in
    has been tested.
-   [ ] You tested a new SSH connection after making the changes.

**Safety reminder:** Keep access to Kala's monitor and keyboard while
changing SSH or firewall settings. Do not remove the only working way
into the server. Never share your private SSH key, password or
passphrase.

**Reuse:** This guide can be used for other Ubuntu servers too. Change
the computer names, usernames and network addresses to match each setup.
