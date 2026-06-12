# Ubuntu Mail Server Setup

This project automates the deployment of a basic mail server on Ubuntu using:

* Postfix (SMTP server)
* Dovecot (IMAP/POP3 server)
* SpamAssassin (spam filtering)
* OpenDKIM (email signing)
* Fail2Ban (brute-force protection)
* Let's Encrypt TLS certificates
* UFW firewall

## Features

* Interactive setup wizard
* Automatic package installation
* TLS certificate generation with Let's Encrypt
* SMTP and IMAP configuration
* Spam filtering
* DKIM email signing
* Basic brute-force protection
* Firewall configuration
* DNS record guidance

## Requirements

* Ubuntu Server 22.04 or newer
* Root or sudo access
* Public static IP address
* A registered domain name
* DNS management access
* Ports 25, 465, 587, 143, and 993 open

## Installation

Download the script and make it executable:

```bash
chmod +x mailserver-setup.sh
```

Run the installer:

```bash
sudo ./mailserver-setup.sh
```

The script will prompt for:

* Domain name (example.com)
* Mail hostname (mail.example.com)
* Administrative email address

## DNS Configuration

After installation, configure the following DNS records.

### A Record

```text
mail.example.com -> SERVER_IP
```

### MX Record

```text
example.com -> mail.example.com
```

### SPF Record

```text
v=spf1 mx a ip4:SERVER_IP ~all
```

### DKIM Record

The installer generates a DKIM record and displays it at the end of setup. Add the generated TXT record to your DNS provider.

### DMARC Record

```text
Host: _dmarc.example.com

Value:
v=DMARC1; p=quarantine; rua=mailto:postmaster@example.com
```

## Testing

Verify SMTP TLS:

```bash
openssl s_client -connect mail.example.com:587 -starttls smtp
```

Check service status:

```bash
systemctl status postfix
systemctl status dovecot
systemctl status spamassassin
systemctl status fail2ban
systemctl status opendkim
```

View mail logs:

```bash
tail -f /var/log/mail.log
```

## Security Notes

This script provides a basic mail server configuration suitable for testing and small deployments.

For production environments, consider adding:

* Rspamd
* ClamAV antivirus
* DNSBL protection
* Reverse DNS (PTR) validation
* Monitoring and alerting
* Automated backups
* Multi-domain support
* Database-backed virtual mailboxes

## Troubleshooting

### Port 25 Blocked

Many cloud providers block outbound port 25 by default. Contact your hosting provider to request removal of the restriction.

### TLS Certificate Failed

Ensure:

* The hostname resolves to the server IP.
* Port 80 is accessible from the internet.
* DNS propagation is complete.

### Mail Sent to Spam

Verify:

* SPF record is correct.
* DKIM is enabled and validated.
* DMARC record exists.
* Reverse DNS (PTR) matches the mail hostname.

## Disclaimer

This project is provided as-is. Always test thoroughly before using in a production environment and keep your server updated with security patches.
