#!/bin/bash

set -e

# Colors
GREEN="\e[32m"
RED="\e[31m"
NC="\e[0m"

if [[ $EUID -ne 0 ]]; then
    echo -e "${RED}Run as root${NC}"
    exit 1
fi

echo "======================================="
echo " Ubuntu Mail Server Setup"
echo "======================================="

read -p "Enter your domain (example.com): " DOMAIN
read -p "Enter mail hostname (mail.example.com): " HOSTNAME
read -p "Email for Let's Encrypt notifications: " ADMIN_EMAIL

echo
echo "Domain: $DOMAIN"
echo "Hostname: $HOSTNAME"
echo

read -p "Continue? (y/n): " CONFIRM

[[ "$CONFIRM" != "y" ]] && exit 0

echo -e "${GREEN}Updating system...${NC}"

apt update
apt upgrade -y

echo -e "${GREEN}Installing packages...${NC}"

DEBIAN_FRONTEND=noninteractive apt install -y \
    postfix \
    postfix-pcre \
    dovecot-core \
    dovecot-imapd \
    dovecot-pop3d \
    spamassassin \
    spamc \
    fail2ban \
    certbot \
    opendkim \
    opendkim-tools \
    ufw \
    mailutils

echo -e "${GREEN}Setting hostname...${NC}"

hostnamectl set-hostname "$HOSTNAME"

grep -q "$HOSTNAME" /etc/hosts || \
echo "127.0.1.1 $HOSTNAME" >> /etc/hosts

echo -e "${GREEN}Configuring firewall...${NC}"

ufw allow 22/tcp
ufw allow 25/tcp
ufw allow 465/tcp
ufw allow 587/tcp
ufw allow 143/tcp
ufw allow 993/tcp

ufw --force enable

echo -e "${GREEN}Obtaining TLS certificate...${NC}"

certbot certonly \
    --standalone \
    --agree-tos \
    --non-interactive \
    --email "$ADMIN_EMAIL" \
    -d "$HOSTNAME"

CERT="/etc/letsencrypt/live/$HOSTNAME/fullchain.pem"
KEY="/etc/letsencrypt/live/$HOSTNAME/privkey.pem"

echo -e "${GREEN}Configuring Postfix...${NC}"

postconf -e "myhostname = $HOSTNAME"
postconf -e "mydomain = $DOMAIN"
postconf -e "myorigin = \$mydomain"
postconf -e "inet_interfaces = all"
postconf -e "mydestination = localhost"
postconf -e "home_mailbox = Maildir/"
postconf -e "smtpd_tls_cert_file = $CERT"
postconf -e "smtpd_tls_key_file = $KEY"
postconf -e "smtpd_use_tls = yes"
postconf -e "smtp_tls_security_level = may"
postconf -e "smtpd_tls_security_level = may"
postconf -e "smtpd_tls_auth_only = yes"

echo -e "${GREEN}Configuring Dovecot...${NC}"

sed -i \
's/^#mail_location.*/mail_location = maildir:~\/Maildir/' \
/etc/dovecot/conf.d/10-mail.conf

cat >/etc/dovecot/conf.d/10-ssl.conf <<EOF
ssl = required
ssl_cert = <$CERT
ssl_key = <$KEY
EOF

echo -e "${GREEN}Enabling SpamAssassin...${NC}"

sed -i 's/ENABLED=0/ENABLED=1/' \
/etc/default/spamassassin

systemctl enable spamassassin
systemctl restart spamassassin

echo -e "${GREEN}Configuring Fail2Ban...${NC}"

cat >/etc/fail2ban/jail.local <<EOF
[DEFAULT]
bantime = 1h
findtime = 10m
maxretry = 5

[postfix]
enabled = true

[dovecot]
enabled = true
EOF

systemctl enable fail2ban
systemctl restart fail2ban

echo -e "${GREEN}Configuring OpenDKIM...${NC}"

mkdir -p /etc/opendkim/keys/$DOMAIN

opendkim-genkey \
    -D /etc/opendkim/keys/$DOMAIN \
    -d $DOMAIN \
    -s mail

chown opendkim:opendkim \
    /etc/opendkim/keys/$DOMAIN/mail.private

cat >/etc/opendkim/KeyTable <<EOF
mail._domainkey.$DOMAIN $DOMAIN:mail:/etc/opendkim/keys/$DOMAIN/mail.private
EOF

cat >/etc/opendkim/SigningTable <<EOF
*@$DOMAIN mail._domainkey.$DOMAIN
EOF

cat >/etc/opendkim/TrustedHosts <<EOF
127.0.0.1
localhost
$DOMAIN
EOF

echo -e "${GREEN}Enabling services...${NC}"

systemctl enable postfix
systemctl enable dovecot
systemctl enable opendkim

systemctl restart postfix
systemctl restart dovecot
systemctl restart opendkim

echo
echo "======================================="
echo " DNS RECORDS REQUIRED"
echo "======================================="
echo

echo "MX:"
echo "$DOMAIN -> $HOSTNAME"

echo
echo "SPF:"
echo "v=spf1 mx a ip4:YOUR_SERVER_IP ~all"

echo
echo "DKIM:"
cat /etc/opendkim/keys/$DOMAIN/mail.txt

echo
echo "DMARC:"
echo "_dmarc.$DOMAIN TXT"
echo "v=DMARC1; p=quarantine; rua=mailto:postmaster@$DOMAIN"

echo
echo "======================================="
echo " MAIL SERVER READY"
echo "======================================="
echo
echo "Test TLS:"
echo "openssl s_client -connect $HOSTNAME:587 -starttls smtp"
echo
