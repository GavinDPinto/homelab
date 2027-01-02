#!/usr/bin/env bash
# Hides private details in logs, which are public: emails, tailnet name, MACs, IPs
sed -uE \
  -e 's/[[:alnum:]._%+-]+@[[:alnum:]-]+\.[[:alnum:].-]+/<email>/g' \
  -e 's/[[:alnum:].-]+\.ts\.net/<tailnet>/g' \
  -e 's/([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}/<mac>/g' \
  -e 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<ip>/g' \
  -e 's/([[:xdigit:]]{1,4}:){3,7}[[:xdigit:]]{1,4}/<ip>/g' \
  -e 's/[[:xdigit:]:]*::[[:xdigit:]:]*/<ip>/g'
