#!/bin/bash
# ===================================================================================================
# PT Docker 应用管理 — PTtools v2
# 扁平 configs/docker-compose/*.yml，无错误子目录
# ===================================================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
GRAY='\033[0;90m'
NC='\033[0m'

DOCKER_DIR="${1:-${DOCKER_DIR:-/opt/docker}}"
DOWNLOADS_DIR="${2:-${DOWNLOADS_DIR:-/opt/downloads}}"
LOG_DIR="${3:-${LOG_DIR:-/opt/logs/pttools}}"
GITHUB_RAW="${4:-${GITHUB_RAW:-https://raw.githubusercontent.com/everett7623/PTtools/main}}"
PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
PTDOCKER_LOG_FILE="$LOG_DIR/ptdocker.log"
PTTOOLS_INSTALLED="${PTTOOLS_INSTALLED:-/etc/pttools/installed.list}"

log_message() {
    mkdir -p "$LOG_DIR" &>/dev/null
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1" >> "$PTDOCKER_LOG_FILE"
}

# id;name;app_dir;yml;label;port;type
declare -a ALL_APPS_DATA=(
"1;qBittorrent 4.3.8 (回主菜单);qb_native_438;;⭐;N/A;native_redirect"
"2;qBittorrent 4.3.9 (回主菜单);qb_native_439;;⭐;N/A;native_redirect"
"3;qBittorrent 4.6.7;qbittorrent;qbittorrent-4.6.7.yml;;8080;docker"
"4;qBittorrent 最新版;qbittorrent-latest;qbittorrent-latest.yml;🔥;8090;docker"
"5;Transmission 4.0.5;transmission;transmission.yml;;9091;docker"
"6;Aria2;aria2;aria2.yml;;6800;docker"
"7;IYUUPlus;iyuuplus;iyuuplus.yml;🔥;8780;docker"
"8;MoviePilot;moviepilot;moviepilot.yml;🔥;3000;docker"
"9;Vertex;vertex;vertex.yml;;3333;docker"
"10;Cross-Seed;cross-seed;cross-seed.yml;;2468;docker"
"11;ReseedPuppy;reseedpuppy;reseedpuppy.yml;;5000;docker"
"12;Sonarr;sonarr;sonarr.yml;;8989;docker"
"13;Radarr;radarr;radarr.yml;;7878;docker"
"14;Lidarr;lidarr;lidarr.yml;;8686;docker"
"15;Prowlarr;prowlarr;prowlarr.yml;;9696;docker"
"16;Autobrr;autobrr;autobrr.yml;;7337;docker"
"17;Bazarr;bazarr;bazarr.yml;;6767;docker"
"18;Jackett;jackett;jackett.yml;;9117;docker"
"19;Flexget;flexget;flexget.yml;;5050;docker"
"20;Emby;emby;emby.yml;🔥;8096;docker"
"21;Jellyfin;jellyfin;jellyfin.yml;;8096;docker"
"22;Plex;plex;plex.yml;;32400;docker"
"23;Navidrome;navidrome;navidrome.yml;;4533;docker"
"24;Audiobookshelf;audiobookshelf;audiobookshelf.yml;;6875;docker"
"25;Calibre-Web;calibre-web;calibre-web.yml;;8083;docker"
"26;Komga;komga;komga.yml;;8082;docker"
"27;Music-Tag;music-tag;music-tag.yml;;8000;docker"
"28;Filebrowser;filebrowser;filebrowser.yml;🔥;8082;docker"
"29;Clouddrive2;clouddrive2;clouddrive2.yml;;19798;docker"
"30;Frps;frps;frps.yml;;7000;docker"
"31;Frpc;frpc;frpc.yml;;N/A;docker"
"32;Lucky;lucky;lucky.yml;;16601;docker"
"33;Homepage;homepage;homepage.yml;;3001;docker"
"34;Sun-Panel;sun-panel;sun-panel.yml;;3002;docker"
"35;CookieCloud;cookiecloud;cookiecloud.yml;;8088;docker"
"36;Watchtower;watchtower;watchtower.yml;;N/A;docker"
"37;Netdata;netdata;netdata.yml;;19999;docker"
"38;Qiandao;qiandao;qiandao.yml;;8923;docker"
"39;Metatube;metatube;metatube.yml;🔖;8001;docker"
"40;Byte-Muse;byte-muse;byte-muse.yml;🔖;8002;docker"
"41;Ikaros;ikaros;ikaros.yml;🔖;9999;docker"
"42;Alist;alist;alist.yml;;5244;docker"
"43;NasTools;nastools;nastools.yml;;3003;docker"
"44;ChineseSubFinder;chinesesubfinder;chinesesubfinder.yml;;19035;docker"
)

declare -a CATEGORIES_META=(
"download_clients;下载客户端;1 2 3 4 5 6"
"pt_automation;PT自动化;7 8 9 10 11 12 13 14 15 16 17 18 19"
"media_servers;媒体服务器;20 21 22 23 24 25 26 27"
"network_files;网络与文件;28 29 30 31 32 33 34 35"
"system_tools;系统工具;36 37 38"
"pt_special;PT专区;39 40 41 42 43 44"
)

declare -A APP_MAP_NAME APP_MAP_APP_DIR APP_MAP_YML APP_MAP_LABEL APP_MAP_PORT APP_MAP_TYPE
declare -A CATEGORY_APPS_IDS
current_max_display_name_len=0

for app_data_str in "${ALL_APPS_DATA[@]}"; do
    IFS=';' read -r id name app_name_dir yml_file label port type <<< "$app_data_str"
    APP_MAP_NAME[$id]="$name"
    APP_MAP_APP_DIR[$id]="$app_name_dir"
    APP_MAP_YML[$id]="$yml_file"
    APP_MAP_LABEL[$id]="$label"
    APP_MAP_PORT[$id]="$port"
    APP_MAP_TYPE[$id]="$type"
    clean_name="${name} ${label}"
    name_len=${#clean_name}
    (( name_len > current_max_display_name_len )) && current_max_display_name_len=$name_len
done

for cat_meta_str in "${CATEGORIES_META[@]}"; do
    IFS=';' read -r cat_key _ cat_ids_list <<< "$cat_meta_str"
    CATEGORY_APPS_IDS[$cat_key]="$cat_ids_list"
done

docker_compose_bin() {
    if docker compose version &>/dev/null; then echo "docker compose"
    elif command -v docker-compose &>/dev/null; then echo "docker-compose"
    else echo ""; fi
}

ensure_dir_perms() {
    mkdir -p "$1"
    chown -R "${PUID}:${PGID}" "$1" 2>/dev/null || true
    chmod -R 775 "$1" 2>/dev/null || true
}

registry_add_docker() {
    mkdir -p "$(dirname "$PTTOOLS_INSTALLED")"
    touch "$PTTOOLS_INSTALLED"
    local name="$1" path="$2" port="$3" yml="$4"
    grep -v "^${name}|docker|" "$PTTOOLS_INSTALLED" > "${PTTOOLS_INSTALLED}.tmp" 2>/dev/null || true
    mv -f "${PTTOOLS_INSTALLED}.tmp" "$PTTOOLS_INSTALLED"
    echo "${name}|docker|${path}|${port}|$(date -Iseconds)|${yml}" >> "$PTTOOLS_INSTALLED"
}

fetch_compose() {
    local yml_file="$1" dest="$2"
    local root="${PTTOOLS_ROOT:-}"
    if [[ -n "$root" && -f "$root/configs/docker-compose/${yml_file}" ]]; then
        cp "$root/configs/docker-compose/${yml_file}" "$dest"
        return 0
    fi
    # flat path — no fake subdirectory
    local url="${GITHUB_RAW}/configs/docker-compose/${yml_file}"
    curl -fsSL --retry 3 --retry-delay 2 "$url" -o "$dest" &>> "$PTDOCKER_LOG_FILE"
}

patch_compose() {
    local file="$1" app_dir="$2"
    local app_config_dir="${DOCKER_DIR}/${app_dir}/config"
    sed -i -E "s|/opt/docker/[^/]+/config|${app_config_dir}|g" "$file"
    sed -i -E "s|/opt/docker/[^\"':[:space:]]+|${DOCKER_DIR}/${app_dir}|g" "$file"
    sed -i "s|/opt/downloads|${DOWNLOADS_DIR}|g" "$file"
}

extract_cname() {
    grep -E '^\s*container_name:' "$1" | head -1 | awk '{print $2}' | tr -d "\"'"
}

show_title() {
    clear
    echo -e "${CYAN}==============================================================================${NC}"
    echo -e "${WHITE}                       PTtools Docker 应用安装${NC}"
    echo -e "${CYAN}==============================================================================${NC}"
    echo -e "${YELLOW}安装目录: ${DOCKER_DIR}  |  下载: ${DOWNLOADS_DIR}${NC}"
    echo -e "${CYAN}==============================================================================${NC}"
    echo
}

show_menu() {
    show_title
    local cols
    cols=$(tput cols 2>/dev/null || echo 80)
    local num_columns=3
    if (( cols < 100 )); then num_columns=1; fi
    if (( cols >= 100 && cols < 140 )); then num_columns=2; fi

    declare -a category_keys=("download_clients" "pt_automation" "media_servers" "network_files" "system_tools" "pt_special")
    declare -A cat_titles
    for cat_meta_str in "${CATEGORIES_META[@]}"; do
        IFS=';' read -r cat_key cat_display _ <<< "$cat_meta_str"
        cat_titles[$cat_key]="$cat_display"
    done

    if (( num_columns == 1 )); then
        for key in "${category_keys[@]}"; do
            echo -e "${CYAN}== ${cat_titles[$key]} ==${NC}"
            for app_id in ${CATEGORY_APPS_IDS[$key]}; do
                echo -e "  ${WHITE}${app_id}.${NC} ${APP_MAP_NAME[$app_id]} ${APP_MAP_LABEL[$app_id]}"
            done
            echo
        done
    else
        # simple multi-column by category blocks
        for key in "${category_keys[@]}"; do
            echo -e "${CYAN}-- ${cat_titles[$key]} --${NC}"
            local line="" count=0
            for app_id in ${CATEGORY_APPS_IDS[$key]}; do
                local cell
                printf -v cell "%-28s" "${app_id}. ${APP_MAP_NAME[$app_id]} ${APP_MAP_LABEL[$app_id]}"
                line+="$cell"
                count=$((count + 1))
                if (( count % num_columns == 0 )); then
                    echo -e "${WHITE}${line}${NC}"
                    line=""
                fi
            done
            [[ -n "$line" ]] && echo -e "${WHITE}${line}${NC}"
            echo
        done
    fi

    echo -e "${YELLOW}88. 热门/推荐套餐批量安装${NC}"
    echo -e "${YELLOW}99. 返回主菜单${NC}"
    echo -e "${RED}0. 退出${NC}"
    echo
}

install_docker_app() {
    local app_id="$1"
    local app_name="${APP_MAP_NAME[$app_id]}"
    local app_name_dir="${APP_MAP_APP_DIR[$app_id]}"
    local yml_file="${APP_MAP_YML[$app_id]}"
    local default_port="${APP_MAP_PORT[$app_id]}"

    if [[ -z "$yml_file" ]]; then
        echo -e "${RED}该条目无 Compose 文件${NC}"
        return 1
    fi

    log_message "安装 $app_name -> $yml_file (flat URL)"
    echo -e "${BLUE}正在安装 ${app_name}...${NC}"

    if ! command -v docker &>/dev/null || [[ -z "$(docker_compose_bin)" ]]; then
        echo -e "${RED}需要 Docker 与 Compose${NC}"
        return 1
    fi

    local app_root="${DOCKER_DIR}/${app_name_dir}"
    local app_config="${app_root}/config"
    ensure_dir_perms "$app_config"
    ensure_dir_perms "$DOWNLOADS_DIR"

    local compose_path="${app_root}/${yml_file}"
    mkdir -p "$app_root"
    if ! fetch_compose "$yml_file" "$compose_path"; then
        echo -e "${RED}下载失败: ${GITHUB_RAW}/configs/docker-compose/${yml_file}${NC}"
        return 1
    fi
    patch_compose "$compose_path" "$app_name_dir"

    local dc
    dc="$(docker_compose_bin)"
    local prev
    prev="$(pwd)"
    cd "$app_root" || return 1
    if ! $dc -f "$yml_file" up -d &>> "$PTDOCKER_LOG_FILE"; then
        echo -e "${RED}启动失败，见 ${PTDOCKER_LOG_FILE}${NC}"
        cd "$prev" || true
        return 1
    fi
    cd "$prev" || true

    local cname
    cname="$(extract_cname "$compose_path")"
    cname="${cname:-$app_name_dir}"
    sleep 3
    if docker ps --format '{{.Names}}' | grep -q "$cname"; then
        echo -e "${GREEN}容器 ${cname} 运行中${NC}"
    else
        echo -e "${YELLOW}请用 docker ps 确认容器状态 (${cname})${NC}"
    fi

    registry_add_docker "$app_name_dir" "$app_root" "$default_port" "$yml_file"
    echo -e "${GREEN}✅ ${app_name} 安装成功${NC}"
    echo -e "路径: ${app_root}"
    if [[ "$default_port" != "N/A" ]]; then
        echo -e "访问: http://你的服务器IP:${default_port}"
    fi
    return 0
}

install_popular_stack() {
    echo -e "${CYAN}批量套餐${NC}"
    echo "1. 下载管理 (QB4.6.7 + Transmission + Aria2 + Vertex)"
    echo "2. 媒体服务 (Emby + Jellyfin + Navidrome)"
    echo "3. 自动化 (MoviePilot + IYUUPlus + Sonarr + Radarr)"
    echo "4. 完整 PT 栈"
    echo "5. 热门推荐"
    echo "0. 返回"
    local stack_choice
    read -r -p "请选择: " stack_choice
    local apps_to_install_ids=()
    case $stack_choice in
        1) apps_to_install_ids=("3" "5" "6" "9") ;;
        2) apps_to_install_ids=("20" "21" "23") ;;
        3) apps_to_install_ids=("8" "7" "12" "13") ;;
        4) apps_to_install_ids=("3" "5" "20" "8" "7" "12" "13" "9" "16" "33" "36" "37") ;;
        5) apps_to_install_ids=("4" "8" "7" "20" "33" "36" "28" "39") ;;
        0) return ;;
        *) echo -e "${RED}无效选择${NC}"; return ;;
    esac
    local ok=0 fail=0
    for app_id in "${apps_to_install_ids[@]}"; do
        if install_docker_app "$app_id"; then ok=$((ok+1)); else fail=$((fail+1)); fi
    done
    echo -e "${GREEN}成功: ${ok}${NC}  ${RED}失败: ${fail}${NC}"
}

handle_choice() {
    local choices
    read -r -p "$(echo -e "${CYAN}输入序号(多选空格分隔): ${NC}")" choices
    [[ -z "$choices" ]] && { echo -e "${RED}未选择${NC}"; return 0; }
    local selected_app_ids
    read -ra selected_app_ids <<< "$choices"
    for app_id in "${selected_app_ids[@]}"; do
        case "$app_id" in
            88) install_popular_stack; continue ;;
            99) return 99 ;;
            0) exit 0 ;;
        esac
        local app_type="${APP_MAP_TYPE[$app_id]}"
        if [[ -z "$app_type" ]]; then
            echo -e "${RED}无效: ${app_id}${NC}"
            continue
        fi
        if [[ "$app_type" == "native_redirect" ]]; then
            echo -e "${YELLOW}请返回主菜单安装经典编译版 QB${NC}"
        else
            install_docker_app "$app_id"
        fi
        echo
    done
    return 0
}

main() {
    log_message "ptdocker start DOCKER_DIR=$DOCKER_DIR"
    if ! command -v docker &>/dev/null; then
        echo -e "${RED}Docker 未安装${NC}"
        return 1
    fi
    if [[ -z "$(docker_compose_bin)" ]]; then
        echo -e "${RED}Docker Compose 未安装${NC}"
        return 1
    fi
    while true; do
        show_menu
        handle_choice
        local rc=$?
        if [[ $rc -eq 99 ]]; then return 0; fi
        read -r -p "$(echo -e "${YELLOW}按回车继续...${NC}")" _
    done
}

main "$@"
