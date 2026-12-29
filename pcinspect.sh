#!/usr/bin/env bash
# PCInspect - All-in-One Linux Hardware Health & Benchmark Inspector
# Single-file, pure ASCII, zero required external dependencies.

set -u

SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"
ORIG_USER="${SUDO_USER:-$(id -un)}"
ORIG_HOME="$(eval echo "~$ORIG_USER" 2>/dev/null || echo "$HOME")"

if [ -t 1 ]; then
    C_RESET="\033[0m"
    C_CYAN="\033[0;36m"
    C_GREEN="\033[0;32m"
    C_YELLOW="\033[0;33m"
    C_RED="\033[0;31m"
    C_WHITE="\033[1;37m"
    C_GRAY="\033[0;90m"
else
    C_RESET=""; C_CYAN=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_WHITE=""; C_GRAY=""
fi

has_cmd() { command -v "$1" >/dev/null 2>&1; }

pause_return() {
    printf "\n${C_GRAY}Press Enter to return to menu...${C_RESET}"
    read -r _
}

show_header() {
    clear 2>/dev/null || true
    printf "${C_CYAN}==================================================================${C_RESET}\n"
    printf "${C_CYAN}     PCInspect - Used PC Hardware Health & Benchmark Tool         ${C_RESET}\n"
    printf "${C_CYAN}==================================================================${C_RESET}\n"
    printf "${C_GRAY}  Time: %s${C_RESET}\n\n" "$(date '+%Y-%m-%d %H:%M:%S')"
}

detect_battery_path() {
    for p in /sys/class/power_supply/BAT*; do
        [ -d "$p" ] && { echo "$p"; return 0; }
    done
    return 1
}

build_full_report() {
    printf "==================================================================\n"
    printf "            PCInspect - Hardware Health & Audit Report            \n"
    printf "==================================================================\n"
    printf "Generated: %s\n\n" "$(date '+%Y-%m-%d %H:%M:%S')"

    printf "[SYSTEM & DEVICE TYPE]\n"
    if bat_dir="$(detect_battery_path)"; then
        printf "  Device Type    : Laptop / Portable (Battery Present)\n"
    else
        printf "  Device Type    : Desktop / No Battery Detected\n"
    fi
    [ -r /sys/class/dmi/id/sys_vendor ] && printf "  Vendor         : %s\n" "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)"
    [ -r /sys/class/dmi/id/product_name ] && printf "  Model          : %s\n" "$(cat /sys/class/dmi/id/product_name 2>/dev/null)"
    [ -r /sys/class/dmi/id/bios_version ] && printf "  BIOS Version   : %s\n" "$(cat /sys/class/dmi/id/bios_version 2>/dev/null)"
    [ -r /sys/class/dmi/id/bios_date ] && printf "  BIOS Date      : %s\n" "$(cat /sys/class/dmi/id/bios_date 2>/dev/null)"
    printf "  Kernel / Arch  : %s (%s)\n" "$(uname -r)" "$(uname -m)"
    printf "  Uptime         : %s\n\n" "$(uptime -p 2>/dev/null || uptime)"

    printf "[CPU]\n"
    if has_cmd lscpu; then
        lscpu | awk -F: '/Model name|CPU\(s\):|Thread|Core|MHz/ {gsub(/^[ \t]+/, "", $2); printf "  %-16s: %s\n", $1, $2}'
    else
        grep -m1 'model name' /proc/cpuinfo 2>/dev/null || true
    fi
    printf "\n"

    printf "[MEMORY (RAM)]\n"
    free -h 2>/dev/null || grep -E 'MemTotal|MemAvailable' /proc/meminfo
    printf "\n"

    printf "[STORAGE]\n"
    lsblk -o NAME,TYPE,SIZE,MODEL,ROTA,TRAN 2>/dev/null || df -h
    printf "\n"

    printf "[GRAPHICS (GPU)]\n"
    if has_cmd lspci; then
        lspci | grep -iE 'vga|3d|display' || printf "  (none detected)\n"
    else
        printf "  (lspci not installed)\n"
    fi
}

action_overview() {
    show_header
    printf "${C_WHITE}--- [1] FULL HARDWARE & SYSTEM AGE OVERVIEW ---${C_RESET}\n\n"
    build_full_report
    pause_return
}

action_battery() {
    show_header
    printf "${C_WHITE}--- [2] BATTERY HEALTH & LAPTOP/DESKTOP DETECTION ---${C_RESET}\n\n"
    local bat_dir
    if ! bat_dir="$(detect_battery_path)"; then
        printf "  ${C_CYAN}[DESKTOP] No battery detected. This machine appears to be a Desktop PC.${C_RESET}\n"
        pause_return
        return
    fi

    printf "  ${C_GREEN}[LAPTOP] Battery detected: %s${C_RESET}\n" "$(basename "$bat_dir")"
    [ -r "$bat_dir/capacity" ] && printf "  Current Charge  : %s%%\n" "$(cat "$bat_dir/capacity")"
    [ -r "$bat_dir/status" ]   && printf "  Status          : %s\n" "$(cat "$bat_dir/status")"
    [ -r "$bat_dir/cycle_count" ] && printf "  Cycle Count     : %s\n" "$(cat "$bat_dir/cycle_count")"

    local full="" design="" unit="uWh"
    if [ -r "$bat_dir/energy_full" ] && [ -r "$bat_dir/energy_full_design" ]; then
        full="$(cat "$bat_dir/energy_full")"
        design="$(cat "$bat_dir/energy_full_design")"
    elif [ -r "$bat_dir/charge_full" ] && [ -r "$bat_dir/charge_full_design" ]; then
        full="$(cat "$bat_dir/charge_full")"
        design="$(cat "$bat_dir/charge_full_design")"
        unit="uAh"
    fi

    if [ -n "$full" ] && [ -n "$design" ] && [ "$design" -gt 0 ] 2>/dev/null; then
        local health
        health="$(awk -v f="$full" -v d="$design" 'BEGIN { h=(f/d)*100; if(h>100) h=100; printf "%.1f", h }')"
        printf "  Design Capacity : %s %s\n" "$design" "$unit"
        printf "  Full Charge Cap : %s %s\n" "$full" "$unit"
        printf "  Battery Health  : %s%%\n" "$health"
    fi
    pause_return
}

action_disk_health() {
    show_header
    printf "${C_WHITE}--- [3] DISK HEALTH & SMART STATUS ---${C_RESET}\n\n"
    lsblk -o NAME,SIZE,TYPE,ROTA,TRAN,MODEL,STATE 2>/dev/null || df -h
    printf "\n"
    if has_cmd smartctl; then
        if [ "${EUID:-$(id -u)}" -ne 0 ]; then
            printf "${C_YELLOW}[INFO] Run with sudo to inspect detailed SMART attributes.${C_RESET}\n"
        else
            for dev in /dev/sd? /dev/nvme?n1; do
                [ -e "$dev" ] || continue
                printf "${C_CYAN}=== %s ===${C_RESET}\n" "$dev"
                smartctl -H -A "$dev" 2>/dev/null | grep -iE 'overall-health|result|temperature|power_on|wear|percentage used|reallocated|pending' || true
                printf "\n"
            done
        fi
    else
        printf "${C_GRAY}[INFO] Install smartmontools (smartctl) for detailed SMART health data.${C_RESET}\n"
    fi
    pause_return
}

action_benchmarks() {
    show_header
    printf "${C_WHITE}--- [4] QUICK BENCHMARK (CPU + DISK) ---${C_RESET}\n\n"
    printf "${C_YELLOW}[*] Running CPU compute benchmark...${C_RESET}\n"
    local cpu_out
    cpu_out="$(awk 'BEGIN { for (i=1; i<=3000000; i++) s += sqrt(i); print s }')"
    local t_start t_end elapsed
    t_start="$(date +%s%N 2>/dev/null || date +%s)"
    awk 'BEGIN { for (i=1; i<=3000000; i++) s += sqrt(i); }'
    t_end="$(date +%s%N 2>/dev/null || date +%s)"
    if [ "${#t_start}" -gt 12 ]; then
        elapsed="$(awk -v a="$t_start" -v b="$t_end" 'BEGIN { printf "%.2f", (b-a)/1e9 }')"
    else
        elapsed="$((t_end - t_start))"
    fi
    printf "${C_GREEN}    CPU awk-sqrt (3M ops): %s s${C_RESET}\n" "$elapsed"

    printf "\n${C_YELLOW}[*] Running Disk sequential write benchmark (128 MB)...${C_RESET}\n"
    local tmpf="/tmp/pcinspect_bench_$$.tmp"
    if has_cmd dd; then
        dd if=/dev/zero of="$tmpf" bs=1M count=128 conv=fdatasync 2>&1 | tail -n 1 || true
        printf "${C_YELLOW}[*] Running Disk sequential read benchmark...${C_RESET}\n"
        dd if="$tmpf" of=/dev/null bs=1M 2>&1 | tail -n 1 || true
        rm -f "$tmpf"
    fi
    pause_return
}

action_ram_details() {
    show_header
    printf "${C_WHITE}--- [5] MEMORY (RAM) DETAILS ---${C_RESET}\n\n"
    free -h
    printf "\n"
    if has_cmd dmidecode && [ "${EUID:-$(id -u)}" -eq 0 ]; then
        dmidecode -t memory 2>/dev/null | grep -E 'Size:|Speed:|Manufacturer:|Locator:|Part Number:' | grep -v 'No Module Installed' | head -n 40
    else
        printf "${C_GRAY}[INFO] Run with sudo and dmidecode installed for physical RAM stick/slot info.${C_RESET}\n"
    fi
    pause_return
}

action_export_report() {
    show_header
    printf "${C_WHITE}--- [6] EXPORT FULL HEALTH REPORT (.TXT) ---${C_RESET}\n\n"
    local out="$ORIG_HOME/Desktop/PCInspect-Report-$(date '+%Y%m%d-%H%M%S').txt"
    [ -d "$ORIG_HOME/Desktop" ] || out="$ORIG_HOME/PCInspect-Report-$(date '+%Y%m%d-%H%M%S').txt"
    build_full_report > "$out"
    chown "$ORIG_USER":"$ORIG_USER" "$out" 2>/dev/null || true
    printf "${C_GREEN}[SUCCESS] Report saved to: %s${C_RESET}\n" "$out"
    pause_return
}

action_create_shortcut() {
    show_header
    printf "${C_WHITE}--- [7] CREATE DESKTOP SHORTCUT ---${C_RESET}\n\n"
    local app_dir="$ORIG_HOME/.local/share/applications"
    local desktop_file="$app_dir/pcinspect.desktop"
    mkdir -p "$app_dir"
    cat > "$desktop_file" <<EOF
[Desktop Entry]
Type=Application
Name=PCInspect
Comment=Hardware Health and Benchmark Inspector
Exec=bash "$SCRIPT_PATH"
Icon=$SCRIPT_DIR/assets/logo.png
Terminal=true
Categories=System;Monitor;
EOF
    chmod +x "$desktop_file"
    chown "$ORIG_USER":"$ORIG_USER" "$desktop_file" 2>/dev/null || true
    printf "${C_GREEN}[SUCCESS] Launcher created: %s${C_RESET}\n" "$desktop_file"
    if [ -d "$ORIG_HOME/Desktop" ]; then
        cp -f "$desktop_file" "$ORIG_HOME/Desktop/pcinspect.desktop"
        chmod +x "$ORIG_HOME/Desktop/pcinspect.desktop"
        chown "$ORIG_USER":"$ORIG_USER" "$ORIG_HOME/Desktop/pcinspect.desktop" 2>/dev/null || true
    fi
    pause_return
}

while true; do
    show_header
    printf "  ${C_GREEN}[1]${C_RESET} Full Hardware & System Age Overview\n"
    printf "  ${C_CYAN}[2]${C_RESET} Battery Health & Laptop/Desktop Detection\n"
    printf "  [3] Disk Health, SMART & Attributes\n"
    printf "  ${C_YELLOW}[4]${C_RESET} Quick Benchmark (CPU + Disk Read/Write)\n"
    printf "  [5] Memory (RAM) Details\n"
    printf "  [6] Export Full Health Report (.txt)\n"
    printf "  [7] Create Desktop Shortcut with PCInspect Icon\n"
    printf "  ${C_GRAY}[0] Exit${C_RESET}\n\n"
    printf "${C_CYAN}==================================================================${C_RESET}\n"
    printf "Select an option (0-7): "
    read -r choice
    case "$choice" in
        1) action_overview ;;
        2) action_battery ;;
        3) action_disk_health ;;
        4) action_benchmarks ;;
        5) action_ram_details ;;
        6) action_export_report ;;
        7) action_create_shortcut ;;
        0) printf "${C_GRAY}Bye.${C_RESET}\n"; exit 0 ;;
        *) printf "${C_RED}[WARN] Invalid selection: '%s'${C_RESET}\n" "$choice"; sleep 1 ;;
    esac
done
