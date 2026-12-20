#!/bin/bash

clear

#made by hamBuilder on github
#to save this as a command run:
#chmod +x "TCP-SEND location"
#sudo ln -s "TCP-SEND location" /usr/local/bin/tcp-send

RESET=$'\033[0m'
BOLD=$'\033[1m'
DIM=$'\033[2m'
UNDERLINE=$'\033[4m'
RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
CYAN=$'\033[36m'

PORT=9000
START_PORT=9000
END_PORT=9000
TIMEOUT=0.2
CONTACTS_FILE="${HOME}/.tcp_send_contacts"
USER_FILE="${HOME}/.tcp_send_user"
HIDE_FLAG="/tmp/tcp_send_hide_ip_$$"
PASS_FILE="/tmp/tcp_send_pass_$$"
HIDE_IP=0
open_ports=()

display_ip() {
    if (( HIDE_IP == 1 )); then
        printf '🔒'
    else
        printf '%s' "$1"
    fi
}

terms_and_conditions() {
    clear
    echo "${BOLD}${CYAN}============================================================${RESET}"
    echo "${BOLD}${CYAN}               TCP-SEND - TERMS & CONDITIONS                ${RESET}"
    echo "${BOLD}${CYAN}============================================================${RESET}"
    echo ""
    echo "${BOLD}1. Authorized Use Only${RESET}"
    echo "   You may only scan ports and send messages to devices and"
    echo "   networks that you own or have explicit permission to use."
    echo ""
    echo "${BOLD}2. No Unsolicited Traffic or Disruption${RESET}"
    echo "   Do not use this tool to spam, flood, probe, or disrupt"
    echo "   any system, service, or network."
    echo ""
    echo "${BOLD}3. AES-256 Encrypted Transmission${RESET}"
    echo "   Messages are encrypted with AES-256-CBC using your shared"
    echo "   room password. Keep your password private."
    echo ""
    echo "${BOLD}4. Local Firewall & Port Changes${RESET}"
    echo "   This script opens TCP port ${PORT} on your local machine"
    echo "   and may update your local firewall rules while active."
    echo ""
    echo "${BOLD}5. Author Not Responsible (Zero Liability)${RESET}"
    echo "   The author/creator did not invent TCP."
    echo "   The author/creator of this script is NOT responsible or"
    echo "   liable for anything resulting from your use or misuse of"
    echo "   this software—including damages, data loss, network"
    echo "   blocks, firewall changes, or legal consequences."
    echo ""
    echo "${BOLD}6. No Warranty / Full User Responsibility${RESET}"
    echo "   Provided 'AS IS' without warranty of any kind. By typing"
    echo "   'y', you accept full and sole responsibility for your"
    echo "   actions."
    echo ""
    echo "${YELLOW}------------------------------------------------------------${RESET}"

    while true; do
        read -rp "${BOLD}Do you accept these Terms & Conditions? [y/N]: ${RESET}" AGREE
        case "${AGREE,,}" in
            y|yes)
                echo "${GREEN}Terms accepted.${RESET}"
                sleep 0.5
                clear
                return 0
                ;;
            n|no|"")
                echo "${RED}You must accept the Terms & Conditions to continue. Exiting.${RESET}"
                exit 1
                ;;
            *)
                echo "${YELLOW}Please type 'y' to accept or 'n' to exit.${RESET}"
                ;;
        esac
    done
}

get_secret() {
    while true; do
        read -rsp "Room password (shared secret): " CHAT_PASS
        echo ""
        if [[ -n "$CHAT_PASS" ]]; then
            export CHAT_PASS
            umask 077
            printf '%s' "$CHAT_PASS" > "$PASS_FILE"
            break
        fi
        echo "${RED}Password cannot be empty.${RESET}"
    done
}

get_username() {
    if [[ -s "$USER_FILE" ]]; then
        SAVED_USER=$(<"$USER_FILE")
        read -rp "username [${SAVED_USER}]: " INPUT_USER
        USERNAME="${INPUT_USER:-$SAVED_USER}"
    else
        read -rp "username: " INPUT_USER
        USERNAME="${INPUT_USER:-$(whoami)}"
    fi
    printf '%s' "$USERNAME" > "$USER_FILE"
}

get_ip() {
    touch "$CONTACTS_FILE"

    while true; do
        if [[ -s "$CONTACTS_FILE" ]]; then
            echo "${BOLD}${CYAN}Saved Contacts:${RESET}"
            if (( HIDE_IP == 1 )); then
                awk -F'=' '{printf "%2d. %s=🔒\n", NR, $1}' "$CONTACTS_FILE"
            else
                nl -w2 -s'. ' "$CONTACTS_FILE"
            fi
            echo ""
            read -rp "Enter contact #/name, 'd #' to delete, or new IP: " INPUT

            if [[ "$INPUT" =~ ^[dD][[:space:]]*([0-9]+)$ ]]; then
                DEL_NUM="${BASH_REMATCH[1]}"
                LINE=$(sed -n "${DEL_NUM}p" "$CONTACTS_FILE")
                if [[ -n "$LINE" ]]; then
                    sed -i "${DEL_NUM}d" "$CONTACTS_FILE"
                    if (( HIDE_IP == 1 )); then
                        echo "${YELLOW}Deleted: ${LINE%%=*}=🔒${RESET}"
                    else
                        echo "${YELLOW}Deleted: ${LINE}${RESET}"
                    fi
                else
                    echo "${RED}Invalid contact number.${RESET}"
                fi
                echo ""
                continue
            fi

            if [[ "$INPUT" =~ ^[0-9]+$ ]]; then
                LINE=$(sed -n "${INPUT}p" "$CONTACTS_FILE")
                if [[ -n "$LINE" ]]; then
                    CONTACT_NAME="${LINE%%=*}"
                    HOST="${LINE#*=}"
                    echo "${GREEN}Selected ${CONTACT_NAME} ($(display_ip "$HOST"))${RESET}"
                    return 0
                else
                    echo "${RED}Invalid contact number.${RESET}"
                    echo ""
                    continue
                fi
            fi

            MATCH=$(grep -i "^${INPUT}=" "$CONTACTS_FILE" | head -n 1)
            if [[ -n "$MATCH" ]]; then
                CONTACT_NAME="${MATCH%%=*}"
                HOST="${MATCH#*=}"
                echo "${GREEN}Selected ${CONTACT_NAME} ($(display_ip "$HOST"))${RESET}"
                return 0
            fi

            HOST="$INPUT"
        else
            read -rp "ip: " HOST
        fi

        if [[ ! "$HOST" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
            echo "${RED}Invalid IP or unknown contact '${HOST}'.${RESET}"
            echo ""
            continue
        fi

        CONTACT_NAME="$HOST"

        if ! grep -q "=${HOST}$" "$CONTACTS_FILE"; then
            read -rp "Save to contacts? [y/N]: " save_choice
            if [[ "${save_choice,,}" == "y" || "${save_choice,,}" == "yes" ]]; then
                read -rp "Contact name: " INPUT_NAME
                CONTACT_NAME="${INPUT_NAME:-$HOST}"
                echo "${CONTACT_NAME}=${HOST}" >> "$CONTACTS_FILE"
                echo "${GREEN}Saved '${CONTACT_NAME}' ($(display_ip "$HOST")) to contacts.${RESET}"
            fi
        fi

        return 0
    done
}

ensure_port_9000() {
    echo "${CYAN}Checking local port ${PORT}...${RESET}"

    if ss -tln | grep -qE "[:.]${PORT}[[:space:]]"; then
        echo "${YELLOW}Port ${PORT} is already in use locally. Freeing old listener...${RESET}"
        fuser -k "${PORT}/tcp" >/dev/null 2>&1 || true
        sleep 0.2
    fi

    if command -v ufw >/dev/null 2>&1 && sudo ufw status 2>/dev/null | grep -q "Status: active"; then
        if ! sudo ufw status | grep -qE "${PORT}/tcp.*ALLOW"; then
            echo "${YELLOW}Opening TCP port ${PORT} in UFW...${RESET}"
            sudo ufw allow "${PORT}/tcp" >/dev/null
        fi
    elif command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
        if ! sudo firewall-cmd --list-ports | grep -q "${PORT}/tcp"; then
            echo "${YELLOW}Opening TCP port ${PORT} in firewalld...${RESET}"
            sudo firewall-cmd --add-port="${PORT}/tcp" >/dev/null
        fi
    fi

    python3 -u -c "
import os, socket, subprocess

s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(('0.0.0.0', ${PORT}))
s.listen(5)

while True:
    conn, addr = s.accept()
    raw = conn.recv(8192).strip()
    conn.close()
    if not raw:
        continue
    shown_ip = '🔒' if os.path.exists('${HIDE_FLAG}') else addr[0]
    res = subprocess.run(
        ['openssl', 'enc', '-d', '-aes-256-cbc', '-pbkdf2', '-base64', '-A', '-pass', 'file:${PASS_FILE}'],
        input=raw,
        capture_output=True
    )
    if res.returncode == 0:
        msg = res.stdout.decode(errors='replace').strip()
        print(f'\r\033[K\033[36m[{shown_ip}]\033[0m {msg}\nmessage: ', end='', flush=True)
    else:
        print(f'\r\033[K\033[31m[{shown_ip}] (Rejected: wrong password or unencrypted data)\033[0m\nmessage: ', end='', flush=True)
" &
    LISTENER_PID=$!
    trap 'kill "$LISTENER_PID" 2>/dev/null; rm -f "$HIDE_FLAG" "$PASS_FILE"' EXIT
    sleep 0.2

    if ss -tln | grep -qE "[:.]${PORT}[[:space:]]"; then
        echo "${GREEN}[READY] Local port ${PORT} is open and listening.${RESET}"
    else
        echo "${RED}[ERROR] Failed to bind local port ${PORT}.${RESET}"
        exit 1
    fi
}

send_message() {
    open_ports=()
    for ((port=START_PORT; port<=END_PORT; port++)); do
        if timeout "$TIMEOUT" bash -c "exec 3<>/dev/tcp/${HOST}/${port}" 2>/dev/null; then
            open_ports+=("$port")
            break
        fi
    done

    if ((${#open_ports[@]} == 0)); then
        echo "${RED}No listener found on $(display_ip "$HOST"):${START_PORT}..${END_PORT}.${RESET}"
        return 1
    fi

    TARGET_PORT="${open_ports[0]}"
    PLAINTEXT="${BOLD}${CYAN}[${USERNAME}]${RESET}: ${MESSAGE}"
    ENCRYPTED=$(printf '%s\n' "$PLAINTEXT" | openssl enc -aes-256-cbc -pbkdf2 -base64 -A -pass "file:${PASS_FILE}")

    if printf '%s\n' "$ENCRYPTED" > "/dev/tcp/${HOST}/${TARGET_PORT}" 2>/dev/null; then
        echo "${BOLD}${GREEN}Sent (encrypted) to $(display_ip "$HOST"):${TARGET_PORT}${RESET}"
    else
        echo "${RED}Failed to send to $(display_ip "$HOST"):${TARGET_PORT}${RESET}"
        return 1
    fi
}

DASHBOARD=$(
    echo "           ${UNDERLINE}                            ${RESET}"
    echo "          /##@##/##@@##|~~|##@@##\##@##\ "
    echo "   /=====/=1===/=/######@@######\=\====1\=====\  "
    echo "~~<|1   |    | |    TCP-SEND    | |    |      |>~~"
    echo "   \===0=\=====\=\######@@######/=/==0==/===0=/  "
    echo '          \'"${UNDERLINE}"'##@##\##@@##|~~|##@@##/##@##'"${RESET}"'/ '
    echo ""
    echo "To send press: enter ⇧."
    echo "To exit press Ctrl+C."
    echo "If the message is not received ask the receiver:"
    echo "     to check port 9000 on their firewall."
    echo "     you and the recipiant entered the same room password."
    echo ""
)

redraw_header() {
    clear
    printf '%s\n' "$DASHBOARD"
    echo "${CYAN}You: ${BOLD}${USERNAME}${RESET} ${CYAN}| Chatting with: ${BOLD}${CONTACT_NAME:-$HOST} ($(display_ip "$HOST"))${RESET}"
    echo "${DIM}Commands: /ip | /nick | /pass | /hide-ip | /clear${RESET}"
    echo ""
}

print_screen() {
    redraw_header

    while read -rp "message: " MESSAGE; do
        [[ -z "$MESSAGE" ]] && continue

        case "${MESSAGE,,}" in
            /ip)
                echo ""
                get_ip
                redraw_header
                continue
                ;;
            /nick)
                read -rp "New nickname: " NEW_USER
                if [[ -n "$NEW_USER" ]]; then
                    USERNAME="$NEW_USER"
                    printf '%s' "$USERNAME" > "$USER_FILE"
                fi
                redraw_header
                continue
                ;;
            /pass)
                echo ""
                get_secret
                redraw_header
                echo "${GREEN}Room password updated.${RESET}"
                echo ""
                continue
                ;;
            /hide-ip)
                if (( HIDE_IP == 0 )); then
                    HIDE_IP=1
                    touch "$HIDE_FLAG"
                else
                    HIDE_IP=0
                    rm -f "$HIDE_FLAG"
                fi
                redraw_header
                continue
                ;;
            /clear)
                redraw_header
                continue
                ;;
        esac

        send_message
    done
}

terms_and_conditions
get_secret
ensure_port_9000
get_username
get_ip
print_screen
