#!/usr/bin/env bash
# custom_feed 准备、注册和路径辅助。

get_custom_feed_name() {
    printf '%s\n' "custom_feed"
}

get_custom_feed_source_dir() {
    # install 前本地 src-link 的源目录。
    printf '%s\n' "$BUILD_DIR/$(get_custom_feed_name)"
}

get_custom_feed_worktree_dir() {
    # feeds update 后生成的 feeds/custom_feed 工作树。
    printf '%s\n' "$BUILD_DIR/feeds/$(get_custom_feed_name)"
}

get_custom_feed_package_dir() {
    # feeds install 后生成的 package/feeds/custom_feed 目录。
    printf '%s\n' "$BUILD_DIR/package/feeds/$(get_custom_feed_name)"
}

remove_nested_airoha_npu_package() {
    local package_dir="$1"
    local nested_package_dir="$package_dir/luci-app-airoha-npu"

    if [ -f "$package_dir/Makefile" ] && [ -f "$nested_package_dir/Makefile" ]; then
        if ! rm -rf "$nested_package_dir"; then
            return 1
        fi
        echo "已移除 luci-app-airoha-npu 的重复嵌套包目录：$nested_package_dir"
    fi
}

fix_emmc_health_luci_js_deps() {
    local package_dir="$1"
    local makefile_path="$package_dir/Makefile"

    if [ ! -f "$makefile_path" ]; then
        echo "错误：luci-app-emmc-health Makefile 不存在：$makefile_path" >&2
        return 1
    fi

    if grep -q "luci-js-deps" "$makefile_path"; then
        sed -i '/^[[:space:]]*DEPENDS:=/ s/[[:space:]]*+luci-js-deps//g' "$makefile_path"
        echo "已移除 luci-app-emmc-health 的 luci-js-deps 兼容性依赖。"
    fi
}

fix_airoha_npu_luci_mk() {
    local package_dir="$1"
    local makefile_path

    while IFS= read -r -d '' makefile_path; do
        if grep -qE '^[[:space:]]*include[[:space:]]+\.\./\.\./luci\.mk[[:space:]]*$' "$makefile_path"; then
            sed -i 's|^[[:space:]]*include[[:space:]]\+\.\./\.\./luci\.mk[[:space:]]*$|include $(TOPDIR)/feeds/luci/luci.mk|' "$makefile_path"
            echo "已修复 luci-app-airoha-npu 的 LuCI Makefile 引用：$makefile_path"
        fi
    done < <(find "$package_dir" -type f -name Makefile -print0)
}

write_easytier_version_file() {
    local target_dir="$1"
    local version="$2"
    local target_file="$target_dir/version.mk"
    local tmp_file

    if ! mkdir -p "$target_dir"; then
        return 1
    fi

    tmp_file=$(mktemp "$target_dir/.version.mk.XXXXXX") || return 1
    if ! printf '# Generated from GitHub latest stable EasyTier release.\nEASYTIER_VERSION=%s\n' "$version" >"$tmp_file"; then
        rm -f "$tmp_file"
        return 1
    fi
    if ! mv -f "$tmp_file" "$target_file"; then
        rm -f "$tmp_file"
        return 1
    fi
}

fix_easytier_version_include() {
    local custom_feed_dir="$1"
    local makefile
    local -a makefiles=()

    if [ -f "$custom_feed_dir/easytier/Makefile" ]; then
        makefiles+=("$custom_feed_dir/easytier/Makefile")
    fi
    if [ -f "$custom_feed_dir/luci-app-easytier/luci-app-easytier/Makefile" ]; then
        makefiles+=("$custom_feed_dir/luci-app-easytier/luci-app-easytier/Makefile")
    elif [ -f "$custom_feed_dir/luci-app-easytier/Makefile" ]; then
        makefiles+=("$custom_feed_dir/luci-app-easytier/Makefile")
    fi

    if [ ${#makefiles[@]} -eq 0 ]; then
        echo "错误：未找到 EasyTier 官方包 Makefile。" >&2
        return 1
    fi

    for makefile in "${makefiles[@]}"; do
        if ! grep -q 'EASYTIER_VERSION' "$makefile"; then
            echo "错误：EasyTier Makefile 不再使用 EASYTIER_VERSION：$makefile" >&2
            return 1
        fi
        # OpenWrt 在读取 rules.mk 后，MAKEFILE_LIST 已指向 include/verbose.mk；
        # 必须显式指向 custom_feed 根目录的 version.mk。
        if ! sed -i '/^-include .*version\.mk$/c\-include $(TOPDIR)/custom_feed/version.mk' "$makefile"; then
            echo "错误：无法修正 EasyTier Makefile 的版本包含路径：$makefile" >&2
            return 1
        fi
        if ! grep -Fqx -- '-include $(TOPDIR)/custom_feed/version.mk' "$makefile"; then
            echo "错误：EasyTier Makefile 版本包含路径校验失败：$makefile" >&2
            return 1
        fi
    done
}

register_local_feed_source() {
    local custom_feed_dir="$1"
    local feeds_path="$2"
    local feed_name
    feed_name=$(get_custom_feed_name)

    sed -i "/[[:space:]]$feed_name[[:space:]]/d" "$feeds_path"
    [ -z "$(tail -c 1 "$feeds_path")" ] || echo "" >>"$feeds_path"
    echo "src-link $feed_name $custom_feed_dir" >>"$feeds_path"
    echo "已将 $feed_name 作为本地源 (src-link) 添加到 $feeds_path"
}

install_custom_feed() {
    local feeds_path
    local fullconenat_nft_dir="$BUILD_DIR/package/network/utils/fullconenat-nft"
    local fullconenat_dir="$BUILD_DIR/package/network/utils/fullconenat"
    local custom_feed_dir
    local custom_feed_worktree_dir
    local custom_feed_name
    local easytier_version

    local base_custom_feed_packages=(
        xray-core xray-plugin dns2tcp dns2socks haproxy hysteria \
        naiveproxy shadowsocks-rust sing-box v2ray-core v2ray-geodata geoview v2ray-plugin \
        tuic-client chinadns-ng ipt2socks trojan-plus simple-obfs shadowsocksr-libev \
        v2dat adguardhome \
        taskd luci-lib-xterm luci-lib-taskd \
        lucky luci-app-lucky luci-app-amlogic \
        cups luci-app-cupsd
    )
    local required_feed_dirs=(
        cups tcping v2ray-geodata luci-lib-taskd
        luci-app-netwiz luci-app-adguardhome luci-app-mosdns geo2txt
        luci-app-passwall
        oaf open-app-filter luci-app-oaf lucky luci-app-lucky easytier luci-app-easytier
        luci-app-emmc-health luci-app-airoha-npu luci-app-usteer-plus
    )
    local custom_feed_sources=()
    local missing_feed_dirs=()
    local source_entry
    local repo_label
    local repo_url
    local repo_branch
    local repo_packages
    local repo_package_array=()

    if [ ! -d "$fullconenat_nft_dir" ]; then
        base_custom_feed_packages+=(fullconenat-nft)
    fi
    if [ ! -d "$fullconenat_dir" ]; then
        base_custom_feed_packages+=(fullconenat)
    fi

    # 统一从外部仓库同步指定包，避免分散维护 feeds.conf。
    custom_feed_sources=(
        "Openwrt-Passwall/openwrt-passwall-packages|https://github.com/Openwrt-Passwall/openwrt-passwall-packages.git|main|tcping"
        "kenzok8/small-package|https://github.com/kenzok8/small-package.git||${base_custom_feed_packages[*]}"
        "EasyTier/luci-app-easytier|https://github.com/EasyTier/luci-app-easytier.git|main|easytier luci-app-easytier"
        "destan19/OpenAppFilter|https://github.com/destan19/OpenAppFilter.git|master|oaf open-app-filter luci-app-oaf"
        "huchd0/luci-app-netwiz|https://github.com/huchd0/luci-app-netwiz.git|master|luci-app-netwiz"
        "sbwml/luci-app-mosdns|https://github.com/sbwml/luci-app-mosdns.git|v5|mosdns luci-app-mosdns geo2txt"
        "Openwrt-Passwall/openwrt-passwall|https://github.com/Openwrt-Passwall/openwrt-passwall.git|main|luci-app-passwall"
    )

    feeds_path=$(get_feeds_path)
    custom_feed_name=$(get_custom_feed_name)
    custom_feed_dir=$(get_custom_feed_source_dir)
    custom_feed_worktree_dir=$(get_custom_feed_worktree_dir)

    if ! easytier_version=$(resolve_latest_stable_release_version "EasyTier/EasyTier"); then
        echo "错误：无法确定 EasyTier 最新正式版本。" >&2
        return 1
    fi

    if [ -d "$custom_feed_dir" ]; then
        echo "清理旧的自定义 feed 目录..."
        rm -rf "$custom_feed_dir"
    fi
    mkdir -p "$custom_feed_dir"

    for source_entry in "${custom_feed_sources[@]}"; do
        IFS='|' read -r repo_label repo_url repo_branch repo_packages <<< "$source_entry"
        read -r -a repo_package_array <<< "$repo_packages"

        if ! sync_sparse_packages_to_feed_dir "$repo_url" "$repo_branch" "$custom_feed_dir" "$repo_label" "${repo_package_array[@]}"; then
            rm -rf "$custom_feed_dir"
            return 1
        fi
    done

    if ! sync_repo_root_package_to_feed_dir "https://github.com/ZqinKing/luci-app-adguardhome.git" "" "$custom_feed_dir" "ZqinKing/luci-app-adguardhome" "luci-app-adguardhome" 1; then
        rm -rf "$custom_feed_dir"
        return 1
    fi

    if ! sync_repo_root_package_to_feed_dir "https://github.com/adminchenyu/eMMC-Health.git" "main" "$custom_feed_dir" "adminchenyu/eMMC-Health" "luci-app-emmc-health"; then
        rm -rf "$custom_feed_dir"
        return 1
    fi

    if ! sync_repo_root_package_to_feed_dir "https://github.com/rchen14b/luci-app-airoha-npu.git" "main" "$custom_feed_dir" "rchen14b/luci-app-airoha-npu" "luci-app-airoha-npu"; then
        rm -rf "$custom_feed_dir"
        return 1
    fi

    if ! sync_repo_root_package_to_feed_dir "https://github.com/ZqinKing/luci-app-usteer-plus.git" "" "$custom_feed_dir" "ZqinKing/luci-app-usteer-plus" "luci-app-usteer-plus"; then
        rm -rf "$custom_feed_dir"
        return 1
    fi

    if ! remove_nested_airoha_npu_package "$custom_feed_dir/luci-app-airoha-npu"; then
        rm -rf "$custom_feed_dir"
        return 1
    fi

    if ! fix_airoha_npu_luci_mk "$custom_feed_dir/luci-app-airoha-npu"; then
        rm -rf "$custom_feed_dir"
        return 1
    fi

    if ! fix_emmc_health_luci_js_deps "$custom_feed_dir/luci-app-emmc-health"; then
        rm -rf "$custom_feed_dir"
        return 1
    fi

    if [ ! -f "$custom_feed_dir/easytier/Makefile" ] ||
       { [ ! -f "$custom_feed_dir/luci-app-easytier/Makefile" ] &&
         [ ! -f "$custom_feed_dir/luci-app-easytier/luci-app-easytier/Makefile" ]; }; then
        echo "错误：EasyTier 官方仓库缺少预期的包 Makefile。" >&2
        rm -rf "$custom_feed_dir"
        return 1
    fi

    if ! write_easytier_version_file "$custom_feed_dir" "$easytier_version" ||
       ! write_easytier_version_file "$custom_feed_dir/luci-app-easytier" "$easytier_version"; then
        echo "错误：无法写入 EasyTier 正式版本文件。" >&2
        rm -rf "$custom_feed_dir"
        return 1
    fi
    if ! fix_easytier_version_include "$custom_feed_dir"; then
        rm -rf "$custom_feed_dir"
        return 1
    fi
    echo "EasyTier 已选择 GitHub 最新正式版本：$easytier_version"

    register_local_feed_source "$custom_feed_dir" "$feeds_path"

    echo "正在更新 $custom_feed_name 本地 feed 索引..."
    network_retry ./scripts/feeds update "$custom_feed_name"

    collect_missing_directories "$custom_feed_worktree_dir" required_feed_dirs missing_feed_dirs

    if [ ${#missing_feed_dirs[@]} -ne 0 ]; then
        printf '错误：%s 本地 feed 未生成以下仓库依赖路径：\n' "$custom_feed_name" >&2
        printf '  - %s\n' "${missing_feed_dirs[@]}" >&2
        return 1
    fi

    echo "$custom_feed_name 指定包处理完成并已成功加载到 feeds 体系中！"
}

collect_missing_directories() {
    local base_dir="$1"
    local -n required_dirs_ref="$2"
    local -n missing_dirs_ref="$3"
    local dir_name

    for dir_name in "${required_dirs_ref[@]}"; do
        if [ ! -d "$base_dir/$dir_name" ]; then
            missing_dirs_ref+=("${base_dir#$BUILD_DIR/}/$dir_name")
        fi
    done
}
