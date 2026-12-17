#!/usr/bin/env bash
# =====================================================================
#  SysGuard - Linux Configuration & Recovery Manager
#  OS Lab Project (Bash / Ubuntu)
#
#  Concepts used (marked in comments as [IF], [CASE], [LOOP], [NESTED],
#  [ARRAY], [STRING], [FUNC]):
#    - if / else / elif
#    - switch case (case ... esac)
#    - for / while loops and nested loops
#    - arrays and string handling
#    - functions
#
#  Usage:
#    ./sysguard.sh              start the menu
#    ./sysguard.sh --test       run the automatic self-test
#    ./sysguard.sh --add FILE   add a file to the protected list
#    ./sysguard.sh --reset-demo recreate the 24 demo config files
#    ./sysguard.sh --help       show help
# =====================================================================

VERSION="1.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA_DIR="${SYSGUARD_HOME:-$SCRIPT_DIR/data}"
DEMO_DIR="$SCRIPT_DIR/demo_configs"

# ---------------------------------------------------------------------
# Colours (only when output is a terminal)
# ---------------------------------------------------------------------
if [[ -t 1 ]]; then
    C_TEAL=$'\e[38;5;30m'; C_GREEN=$'\e[38;5;28m'; C_RED=$'\e[38;5;196m'
    C_YELLOW=$'\e[38;5;178m'; C_BOLD=$'\e[1m'; C_RESET=$'\e[0m'
else
    C_TEAL=""; C_GREEN=""; C_RED=""; C_YELLOW=""; C_BOLD=""; C_RESET=""
fi

# Global arrays [ARRAY]
PROTECTED=()      # list of protected file paths
SCAN_PATHS=()     # result of the last scan: path
SCAN_STATUS=()    # result of the last scan: OK / MODIFIED / MISSING ...
MODIFIED_COUNT=0
LAST_BACKUP_ID=""

# =====================================================================
#  [FUNC] Basic helpers
# =====================================================================
set_paths() {
    BACKUP_DIR="$DATA_DIR/backups"
    SAFETY_DIR="$DATA_DIR/pre_restore"
    REPORT_DIR="$DATA_DIR/reports"
    LOG_FILE="$DATA_DIR/history.log"
    LIST_FILE="$DATA_DIR/protected.list"
}

log_event() {
    printf '%s | %s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "${USER:-user}" "$1" >> "$LOG_FILE"
}

line() {   # [LOOP] draw a horizontal line
    local i
    for ((i = 0; i < 50; i++)); do printf '─'; done
    printf '\n'
}

pause_screen() {
    echo
    read -rp "Press Enter to return to the main menu..." _
}

file_hash() {
    sha256sum -- "$1" 2>/dev/null | awk '{print $1}'
}

# convert /etc/hosts  ->  __etc__hosts   [STRING]
flatten() {
    local p="$1"
    printf '%s' "${p//\//__}"
}

# 20261121_103000 -> 2026-11-21 10:30:00   [STRING]
pretty_id() {
    local id="$1"
    printf '%s-%s-%s %s:%s:%s' "${id:0:4}" "${id:4:2}" "${id:6:2}" "${id:9:2}" "${id:11:2}" "${id:13:2}"
}

# =====================================================================
#  [FUNC] Environment setup
# =====================================================================
create_demo_files() {
    # [ARRAY] 24 demo configuration file names
    local names=(
        network hosts hostname resolv ssh_client sshd_server
        fstab crontab sudoers_demo profile bashrc environment
        apt_sources grub_default sysctl limits logrotate rsyslog
        ntp_time firewall ufw_rules cups_printer samba_share apache_site
    )
    local name i
    mkdir -p "$DEMO_DIR"
    for name in "${names[@]}"; do                      # [LOOP]
        {
            echo "# Demo configuration file: ${name^^}"   # [STRING] upper-case
            for ((i = 1; i <= 5; i++)); do                # [NESTED] loop inside loop
                echo "${name}_setting_${i}=value_${i}"
            done
        } > "$DEMO_DIR/${name}.conf"
    done
}

init_env() {
    set_paths
    mkdir -p "$BACKUP_DIR" "$SAFETY_DIR" "$REPORT_DIR"
    touch "$LOG_FILE"

    # [IF] first run: create demo files + default protected list
    if [[ ! -s "$LIST_FILE" ]]; then
        if [[ ! -d "$DEMO_DIR" ]]; then
            create_demo_files
        fi
        {
            echo "# SysGuard protected files - one absolute path per line"
            local f
            for f in "$DEMO_DIR"/*.conf; do echo "$f"; done
        } > "$LIST_FILE"
        log_event "First run: default protected list created"
    fi
    load_protected
}

load_protected() {
    PROTECTED=()
    local f
    while IFS= read -r f; do                           # [LOOP] read file line by line
        [[ -z "$f" || "${f:0:1}" == "#" ]] && continue # skip empty / comment lines
        PROTECTED+=("$f")                              # [ARRAY] append
    done < "$LIST_FILE"
}

add_protected() {
    local f="$1"
    # [IF/ELSE] validation
    if [[ -z "$f" ]]; then
        echo "Usage: $0 --add /full/path/to/file"; return 1
    elif [[ ! -f "$f" ]]; then
        echo "${C_RED}Error:${C_RESET} '$f' is not a regular file."; return 1
    fi
    f="$(readlink -f -- "$f")"
    if grep -qxF -- "$f" "$LIST_FILE"; then
        echo "Already protected: $f"
    else
        echo "$f" >> "$LIST_FILE"
        log_event "Added to protection: $f"
        echo "${C_GREEN}Added:${C_RESET} $f"
    fi
}

# =====================================================================
#  [FUNC] Backup information
# =====================================================================
list_backup_ids() {          # oldest -> newest
    find "$BACKUP_DIR" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | sort
}

latest_backup_id() {
    list_backup_ids | tail -n 1
}

count_backups() {
    list_backup_ids | wc -l
}

get_stored_hash() {          # $1 = backup id, $2 = file path
    P="$2" awk -F'|' '$1 == ENVIRON["P"] {print $2; exit}' "$BACKUP_DIR/$1/manifest.txt"
}

# Compare the protected files with a backup (default: latest).
# Fills SCAN_PATHS, SCAN_STATUS and MODIFIED_COUNT.
scan_changes() {
    local id="${1:-$(latest_backup_id)}"
    local f stored current
    SCAN_PATHS=(); SCAN_STATUS=(); MODIFIED_COUNT=0

    for f in "${PROTECTED[@]}"; do                     # [LOOP]
        SCAN_PATHS+=("$f")
        # [IF / ELIF / ELSE] decide the status of each file
        if [[ -z "$id" ]]; then
            SCAN_STATUS+=("NO-BACKUP")
            continue
        fi
        stored="$(get_stored_hash "$id" "$f")"
        if [[ -z "$stored" ]]; then
            SCAN_STATUS+=("NOT-IN-BACKUP")
        elif [[ ! -e "$f" ]]; then
            SCAN_STATUS+=("MISSING")
            MODIFIED_COUNT=$((MODIFIED_COUNT + 1))
        else
            current="$(file_hash "$f")"
            if [[ -z "$current" ]]; then
                SCAN_STATUS+=("UNREADABLE")
            elif [[ "$current" == "$stored" ]]; then
                SCAN_STATUS+=("OK")
            else
                SCAN_STATUS+=("MODIFIED")
                MODIFIED_COUNT=$((MODIFIED_COUNT + 1))
            fi
        fi
    done
}

status_colour() {            # [CASE] colour for a status word
    case "$1" in
        OK)                    printf '%s' "$C_GREEN" ;;
        MODIFIED|MISSING)      printf '%s' "$C_YELLOW" ;;
        UNREADABLE|NO-BACKUP)  printf '%s' "$C_RED" ;;
        *)                     printf '%s' "$C_RESET" ;;
    esac
}

# =====================================================================
#  [FUNC] Screen: header and menu
# =====================================================================
show_header() {
    [[ -t 1 ]] && clear
    local backups state state_colour
    backups="$(count_backups)"
    scan_changes

    # [IF/ELSE] protection status
    if [[ "$backups" -gt 0 ]]; then
        state="ACTIVE";        state_colour="$C_GREEN$C_BOLD"
    else
        state="NOT PROTECTED"; state_colour="$C_RED$C_BOLD"
    fi

    echo
    echo "${C_TEAL}${C_BOLD}🛡️ S Y S G U A R D${C_RESET}"
    echo "${C_TEAL}${C_BOLD}LINUX CONFIGURATION & RECOVERY MANAGER${C_RESET}"
    echo
    line
    printf '%-22s %s%s%s\n' "Protection Status" "$state_colour" "$state" "$C_RESET"
    printf '%-22s %s\n'      "Protected Files"   "${#PROTECTED[@]}"
    if [[ "$MODIFIED_COUNT" -gt 0 ]]; then
        printf '%-22s %s%02d%s\n' "Modified Files" "$C_YELLOW$C_BOLD" "$MODIFIED_COUNT" "$C_RESET"
    else
        printf '%-22s %02d\n' "Modified Files" "$MODIFIED_COUNT"
    fi
    printf '%-22s %s\n'      "Available Backups" "$backups"
    line
}

show_menu() {
    echo "${C_BOLD}MAIN MENU${C_RESET}"
    line
    echo "${C_GREEN}${C_BOLD}[1]${C_RESET} Create Configuration Backup"
    echo "${C_GREEN}${C_BOLD}[2]${C_RESET} Detect Configuration Changes"
    echo "${C_GREEN}${C_BOLD}[3]${C_RESET} Compare File Versions"
    echo "${C_GREEN}${C_BOLD}[4]${C_RESET} Restore Previous Configuration"
    echo "${C_GREEN}${C_BOLD}[5]${C_RESET} View Backup History"
    echo "${C_GREEN}${C_BOLD}[6]${C_RESET} Generate Protection Report"
    echo "${C_RED}${C_BOLD}[0]${C_RESET} Exit"
    line
}

# Show numbered list of backups (newest first) into the BACKUP_MENU array
show_backup_choices() {
    BACKUP_MENU=()
    local id n=1
    while IFS= read -r id; do                          # [LOOP]
        BACKUP_MENU+=("$id")
        printf '  [%d] %s  (%s files)\n' "$n" "$(pretty_id "$id")" \
            "$(wc -l < "$BACKUP_DIR/$id/manifest.txt")"
        n=$((n + 1))
    done < <(list_backup_ids | sort -r)
}

# =====================================================================
#  [1] Create Configuration Backup
# =====================================================================
do_backup() {                # core function (also used by the self-test)
    local label="${1:-manual}" id base_id n=1 f dest ok=0 skipped=0
    base_id="$(date +%Y%m%d_%H%M%S)"
    id="$base_id"
    while [[ -d "$BACKUP_DIR/$id" ]]; do               # [LOOP] unique id
        id="${base_id}_${n}"; n=$((n + 1))
    done
    mkdir -p "$BACKUP_DIR/$id/files" || return 1
    : > "$BACKUP_DIR/$id/manifest.txt"

    for f in "${PROTECTED[@]}"; do                     # [LOOP]
        dest="$BACKUP_DIR/$id/files/$(flatten "$f")"
        if [[ -f "$f" && -r "$f" ]]; then
            cp -p -- "$f" "$dest"
            printf '%s|%s\n' "$f" "$(file_hash "$f")" >> "$BACKUP_DIR/$id/manifest.txt"
            ok=$((ok + 1))
        else
            skipped=$((skipped + 1))
        fi
    done
    echo "$label" > "$BACKUP_DIR/$id/label"
    LAST_BACKUP_ID="$id"; BACKUP_OK="$ok"; BACKUP_SKIPPED="$skipped"
    log_event "Backup created: $id ($ok files, $skipped skipped)"
}

create_backup_ui() {
    echo "${C_BOLD}CREATE CONFIGURATION BACKUP${C_RESET}"; line
    if [[ "${#PROTECTED[@]}" -eq 0 ]]; then
        echo "${C_RED}No protected files configured.${C_RESET}"; return
    fi
    echo "Backing up ${#PROTECTED[@]} files..."
    do_backup "manual"
    echo "${C_GREEN}Backup created:${C_RESET} $LAST_BACKUP_ID"
    echo "Files saved   : $BACKUP_OK"
    echo "Files skipped : $BACKUP_SKIPPED (missing or unreadable)"
}

# =====================================================================
#  [2] Detect Configuration Changes
# =====================================================================
detect_changes_ui() {
    echo "${C_BOLD}DETECT CONFIGURATION CHANGES${C_RESET}"; line
    local latest; latest="$(latest_backup_id)"
    if [[ -z "$latest" ]]; then
        echo "${C_RED}No backup found. Run option [1] first.${C_RESET}"; return
    fi
    echo "Comparing with backup: $(pretty_id "$latest")"; echo
    scan_changes "$latest"

    local i st
    for i in "${!SCAN_PATHS[@]}"; do                   # [LOOP] over array indexes
        st="${SCAN_STATUS[$i]}"
        printf '  %s%-14s%s %s\n' "$(status_colour "$st")" "$st" "$C_RESET" "${SCAN_PATHS[$i]}"
    done
    echo; line
    if [[ "$MODIFIED_COUNT" -eq 0 ]]; then
        echo "${C_GREEN}All protected files are unchanged.${C_RESET}"
    else
        echo "${C_YELLOW}$MODIFIED_COUNT file(s) changed or missing.${C_RESET}"
        log_event "Change detection: $MODIFIED_COUNT modified"
    fi
}

# =====================================================================
#  [3] Compare File Versions
# =====================================================================
compare_versions_ui() {
    echo "${C_BOLD}COMPARE FILE VERSIONS${C_RESET}"; line
    if [[ "$(count_backups)" -eq 0 ]]; then
        echo "${C_RED}No backup found. Run option [1] first.${C_RESET}"; return
    fi

    local i n=1 fchoice bchoice file id saved
    echo "Protected files:"
    for i in "${!PROTECTED[@]}"; do                    # [LOOP]
        printf '  [%d] %s\n' "$((i + 1))" "${PROTECTED[$i]##*/}"   # [STRING] basename
    done
    read -rp "Choose file number: " fchoice
    if ! [[ "$fchoice" =~ ^[0-9]+$ ]] || (( fchoice < 1 || fchoice > ${#PROTECTED[@]} )); then
        echo "${C_RED}Invalid file number.${C_RESET}"; return
    fi
    file="${PROTECTED[$((fchoice - 1))]}"

    echo; echo "Backups:"
    show_backup_choices
    read -rp "Choose backup number: " bchoice
    if ! [[ "$bchoice" =~ ^[0-9]+$ ]] || (( bchoice < 1 || bchoice > ${#BACKUP_MENU[@]} )); then
        echo "${C_RED}Invalid backup number.${C_RESET}"; return
    fi
    id="${BACKUP_MENU[$((bchoice - 1))]}"
    saved="$BACKUP_DIR/$id/files/$(flatten "$file")"

    echo; line
    if [[ ! -f "$saved" ]]; then
        echo "${C_YELLOW}That file is not stored in this backup.${C_RESET}"
    elif [[ ! -f "$file" ]]; then
        echo "${C_YELLOW}Current file is missing (it exists in the backup).${C_RESET}"
    elif diff -u --label "BACKUP $(pretty_id "$id")" --label "CURRENT" "$saved" "$file"; then
        echo "${C_GREEN}Files are identical.${C_RESET}"
    fi
}

# =====================================================================
#  [4] Restore Previous Configuration
# =====================================================================
restore_one() {              # $1 = backup id, $2 = file path, $3 = safety folder
    local id="$1" f="$2" safe="$3" src
    src="$BACKUP_DIR/$id/files/$(flatten "$f")"
    [[ -f "$src" ]] || return 1
    [[ -f "$f" ]] && cp -p -- "$f" "$safe/$(flatten "$f")"   # keep current copy
    if cp -p -- "$src" "$f" 2>/dev/null; then
        return 0
    else
        sudo cp -p -- "$src" "$f"        # needs root for system files
    fi
}

# mode: all | modified | single   (3rd arg = file for "single")
restore_core() {
    local id="$1" mode="$2" target="${3:-}" safe f i restored=0 failed=0
    safe="$SAFETY_DIR/$(date +%Y%m%d_%H%M%S)"
    mkdir -p "$safe"
    scan_changes "$id"

    for i in "${!PROTECTED[@]}"; do                    # [LOOP]
        f="${PROTECTED[$i]}"
        # [CASE] decide which files to restore
        case "$mode" in
            all)       ;;                                       # every file
            modified)  [[ "${SCAN_STATUS[$i]}" == "MODIFIED" || "${SCAN_STATUS[$i]}" == "MISSING" ]] || continue ;;
            single)    [[ "$f" == "$target" ]] || continue ;;
            *)         echo "Unknown mode: $mode"; return 1 ;;
        esac
        if restore_one "$id" "$f" "$safe"; then
            restored=$((restored + 1))
        else
            failed=$((failed + 1))
        fi
    done
    RESTORED="$restored"; RESTORE_FAILED="$failed"; SAFETY_PATH="$safe"
    log_event "Restore from $id (mode=$mode): $restored restored, $failed failed"
}

restore_ui() {
    echo "${C_BOLD}RESTORE PREVIOUS CONFIGURATION${C_RESET}"; line
    if [[ "$(count_backups)" -eq 0 ]]; then
        echo "${C_RED}No backup found. Run option [1] first.${C_RESET}"; return
    fi
    local bchoice mode_choice fchoice confirm id mode="" target=""

    show_backup_choices
    read -rp "Choose backup number to restore from: " bchoice
    if ! [[ "$bchoice" =~ ^[0-9]+$ ]] || (( bchoice < 1 || bchoice > ${#BACKUP_MENU[@]} )); then
        echo "${C_RED}Invalid backup number.${C_RESET}"; return
    fi
    id="${BACKUP_MENU[$((bchoice - 1))]}"

    echo; echo "What do you want to restore?"
    echo "  [1] All files"
    echo "  [2] Only modified / missing files"
    echo "  [3] One single file"
    read -rp "Choice: " mode_choice

    # [CASE] switch on the user's choice
    case "$mode_choice" in
        1) mode="all" ;;
        2) mode="modified" ;;
        3) mode="single"
           local i
           for i in "${!PROTECTED[@]}"; do
               printf '  [%d] %s\n' "$((i + 1))" "${PROTECTED[$i]##*/}"
           done
           read -rp "File number: " fchoice
           if ! [[ "$fchoice" =~ ^[0-9]+$ ]] || (( fchoice < 1 || fchoice > ${#PROTECTED[@]} )); then
               echo "${C_RED}Invalid file number.${C_RESET}"; return
           fi
           target="${PROTECTED[$((fchoice - 1))]}" ;;
        *) echo "${C_RED}Invalid choice.${C_RESET}"; return ;;
    esac

    read -rp "Restore from $(pretty_id "$id") (mode: $mode)? [y/N]: " confirm
    if [[ "${confirm,,}" != "y" ]]; then                # [STRING] lower-case
        echo "Restore cancelled."; return
    fi

    restore_core "$id" "$mode" "$target"
    echo "${C_GREEN}Restored files :${C_RESET} $RESTORED"
    echo "Failed         : $RESTORE_FAILED"
    echo "Old versions saved in: $SAFETY_PATH"
}

# =====================================================================
#  [5] View Backup History
# =====================================================================
history_ui() {
    echo "${C_BOLD}BACKUP HISTORY${C_RESET}"; line
    local id n=1 size label
    if [[ "$(count_backups)" -eq 0 ]]; then
        echo "No backups yet."
    else
        printf '%-4s %-21s %-7s %-8s %s\n' "No" "Date & Time" "Files" "Size" "Type"
        while IFS= read -r id; do                       # [LOOP]
            size="$(du -sh "$BACKUP_DIR/$id" | cut -f1)"
            label="$(cat "$BACKUP_DIR/$id/label" 2>/dev/null)"
            printf '%-4s %-21s %-7s %-8s %s\n' "$n" "$(pretty_id "$id")" \
                "$(wc -l < "$BACKUP_DIR/$id/manifest.txt")" "$size" "$label"
            n=$((n + 1))
        done < <(list_backup_ids)
    fi
    echo; echo "${C_BOLD}Recent activity log:${C_RESET}"
    tail -n 8 "$LOG_FILE"
}

# =====================================================================
#  [6] Generate Protection Report
# =====================================================================
report_core() {
    local latest report i st ok=0 mod=0 other=0
    latest="$(latest_backup_id)"
    report="$REPORT_DIR/report_$(date +%Y%m%d_%H%M%S).txt"
    scan_changes "$latest"

    # count statuses with a [LOOP] and [CASE]
    for st in "${SCAN_STATUS[@]}"; do
        case "$st" in
            OK)                ok=$((ok + 1)) ;;
            MODIFIED|MISSING)  mod=$((mod + 1)) ;;
            *)                 other=$((other + 1)) ;;
        esac
    done

    {
        echo "======================================================"
        echo "        SYSGUARD PROTECTION REPORT"
        echo "======================================================"
        echo "Generated : $(date '+%Y-%m-%d %H:%M:%S')"
        echo "Host      : $(hostname)"
        echo "User      : ${USER:-unknown}"
        echo
        echo "Protected files : ${#PROTECTED[@]}"
        echo "Unchanged       : $ok"
        echo "Modified/Missing: $mod"
        echo "Other           : $other"
        echo "Total backups   : $(count_backups)"
        echo "Latest backup   : ${latest:-none}"
        echo
        echo "--- File status ---"
        for i in "${!SCAN_PATHS[@]}"; do
            printf '%-14s %s\n' "${SCAN_STATUS[$i]}" "${SCAN_PATHS[$i]}"
        done
        echo
        echo "--- Backups ---"
        list_backup_ids | sort -r | while IFS= read -r id; do
            echo "$(pretty_id "$id")  [$(cat "$BACKUP_DIR/$id/label" 2>/dev/null)]"
        done
    } > "$report"
    REPORT_FILE="$report"
    log_event "Report generated: $report"
}

report_ui() {
    echo "${C_BOLD}GENERATE PROTECTION REPORT${C_RESET}"; line
    report_core
    cat "$REPORT_FILE"
    echo
    echo "${C_GREEN}Report saved:${C_RESET} $REPORT_FILE"
}

# =====================================================================
#  Main menu loop  ([CASE] = switch statement)
# =====================================================================
main_menu() {
    local choice
    while true; do                                      # [LOOP] until Exit
        show_header
        show_menu
        read -rp "Select an option to continue... " choice
        echo
        case "$choice" in
            1) create_backup_ui;    pause_screen ;;
            2) detect_changes_ui;   pause_screen ;;
            3) compare_versions_ui; pause_screen ;;
            4) restore_ui;          pause_screen ;;
            5) history_ui;          pause_screen ;;
            6) report_ui;           pause_screen ;;
            0) echo "Goodbye! Your configurations stay protected."; break ;;
            *) echo "${C_RED}Invalid option. Please choose 0-6.${C_RESET}"; pause_screen ;;
        esac
    done
}

# =====================================================================
#  Automatic self-test:  ./sysguard.sh --test
#  Uses a temporary folder, nothing real is touched.
# =====================================================================
PASS=0; FAIL=0
assert_eq() {                # $1 = description, $2 = expected, $3 = actual
    if [[ "$2" == "$3" ]]; then
        echo "  ${C_GREEN}PASS${C_RESET}  $1"; PASS=$((PASS + 1))
    else
        echo "  ${C_RED}FAIL${C_RESET}  $1 (expected '$2', got '$3')"; FAIL=$((FAIL + 1))
    fi
}

self_test() {
    local tmp i
    tmp="$(mktemp -d)"
    DATA_DIR="$tmp/data"; set_paths
    mkdir -p "$BACKUP_DIR" "$SAFETY_DIR" "$REPORT_DIR"; touch "$LOG_FILE"

    # create 3 test files (loop)
    PROTECTED=()
    for i in 1 2 3; do
        echo "original $i" > "$tmp/file$i.conf"
        PROTECTED+=("$tmp/file$i.conf")
    done
    printf '%s\n' "${PROTECTED[@]}" > "$LIST_FILE"

    echo "${C_BOLD}SysGuard self-test${C_RESET}"; line
    assert_eq "no backups at start"            "0" "$(count_backups)"

    do_backup "test"
    assert_eq "backup created"                 "1" "$(count_backups)"
    assert_eq "3 files saved in backup"        "3" "$BACKUP_OK"

    scan_changes
    assert_eq "no changes right after backup"  "0" "$MODIFIED_COUNT"

    echo "hacked" >> "$tmp/file1.conf"               # modify one file
    rm -f "$tmp/file2.conf"                           # delete one file
    scan_changes
    assert_eq "detects modified + missing"     "2" "$MODIFIED_COUNT"
    assert_eq "file1 is MODIFIED"              "MODIFIED" "${SCAN_STATUS[0]}"
    assert_eq "file2 is MISSING"               "MISSING"  "${SCAN_STATUS[1]}"
    assert_eq "file3 is OK"                    "OK"       "${SCAN_STATUS[2]}"

    restore_core "$LAST_BACKUP_ID" "modified"
    assert_eq "2 files restored"               "2" "$RESTORED"
    scan_changes
    assert_eq "no changes after restore"       "0" "$MODIFIED_COUNT"
    assert_eq "file1 content restored"         "original 1" "$(cat "$tmp/file1.conf")"
    assert_eq "file2 recreated"                "original 2" "$(cat "$tmp/file2.conf")"

    do_backup "test2"
    assert_eq "second backup has unique id"    "2" "$(count_backups)"

    report_core
    assert_eq "report file created"            "yes" "$([[ -s "$REPORT_FILE" ]] && echo yes || echo no)"

    restore_core "$LAST_BACKUP_ID" "single" "$tmp/file3.conf"
    assert_eq "single-file restore works"      "1" "$RESTORED"

    line
    echo "Passed: $PASS   Failed: $FAIL"
    rm -rf "$tmp"
    [[ "$FAIL" -eq 0 ]]
}

usage() {
    cat <<EOF
SysGuard v$VERSION - Linux Configuration & Recovery Manager

  ./sysguard.sh               start the menu
  ./sysguard.sh --test        run the automatic self-test
  ./sysguard.sh --add FILE    protect one more file (full path)
  ./sysguard.sh --reset-demo  recreate the 24 demo config files
  ./sysguard.sh --help        show this help
EOF
}

# =====================================================================
#  Entry point  ([CASE] on command-line arguments)
# =====================================================================
case "${1:-}" in
    "")           init_env; main_menu ;;
    --test|-t)    self_test; exit $? ;;
    --add)        init_env; add_protected "${2:-}" ;;
    --reset-demo) create_demo_files; echo "Demo files recreated in $DEMO_DIR" ;;
    --help|-h)    usage ;;
    *)            echo "Unknown option: $1"; usage; exit 1 ;;
esac
