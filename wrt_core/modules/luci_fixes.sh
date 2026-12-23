#!/usr/bin/env bash
# LuCI 标识、菜单、应用与主题修正。

set_build_signature() {
    local file="$BUILD_DIR/feeds/luci/modules/luci-mod-status/htdocs/luci-static/resources/view/status/include/10_system.js"
    if [ -d "$(dirname "$file")" ] && [ -f $file ]; then
        sed -i "s/(\(luciversion || ''\))/(\1) + (' \/ build by ZqinKing')/g" "$file"
    fi
}

update_menu_location() {
    local samba4_path="$BUILD_DIR/feeds/luci/applications/luci-app-samba4/root/usr/share/luci/menu.d/luci-app-samba4.json"
    if [ -d "$(dirname "$samba4_path")" ] && [ -f "$samba4_path" ]; then
        sed -i 's/nas/services/g' "$samba4_path"
    fi

}

update_maofan() {
    local repo_url="https://github.com/huladabang/luci-theme-maofan.git"
    local dst_theme_path="$BUILD_DIR/feeds/luci/themes/luci-theme-maofan"
    local dst_app_path="$BUILD_DIR/feeds/luci/applications/luci-app-maofan"
    local dst_data_path="$BUILD_DIR/feeds/luci/applications/maofan-data"
    local dst_stun_path="$BUILD_DIR/feeds/luci/applications/maofan-stun"
    local tmp_dir
    local commit_hash
    tmp_dir=$(mktemp -d)

    echo "正在更新 MaoFan 主题和仪表盘..."

    if ! git_retry clone --depth 1 "$repo_url" "$tmp_dir"; then
        echo "错误：从 $repo_url 克隆 MaoFan 仓库失败" >&2
        rm -rf "$tmp_dir"
        exit 1
    fi

    if [ ! -f "$tmp_dir/packages/luci-theme-maofan/Makefile" ] ||
       [ ! -f "$tmp_dir/packages/luci-app-maofan/Makefile" ] ||
       [ ! -f "$tmp_dir/packages/maofan-data/Makefile" ] ||
       [ ! -f "$tmp_dir/packages/maofan-stun/Makefile" ] ||
       [ ! -f "$tmp_dir/packages/luci-theme-maofan/htdocs/luci-static/maofan/cascade.css" ] ||
       [ ! -f "$tmp_dir/packages/luci-theme-maofan/htdocs/luci-static/resources/menu-maofan.js" ] ||
       [ ! -d "$tmp_dir/packages/luci-theme-maofan/ucode/template/themes/maofan" ]; then
        echo "错误：MaoFan 仓库缺少预期的主题、运行时资源或包目录" >&2
        rm -rf "$tmp_dir"
        exit 1
    fi

    commit_hash=$(git -C "$tmp_dir" rev-parse HEAD)
    echo "MaoFan 最新提交: $commit_hash"

    if [ -d "$BUILD_DIR/feeds/luci/themes" ]; then
        find "$BUILD_DIR/feeds/luci/themes" -mindepth 1 -maxdepth 1 ! -name "luci-theme-maofan" -exec rm -rf -- {} +
    fi
    if [ -d "$BUILD_DIR/package/feeds/luci" ]; then
        find "$BUILD_DIR/package/feeds/luci" -mindepth 1 -maxdepth 1 -name "luci-theme-*" ! -name "luci-theme-maofan" -exec rm -rf -- {} +
    fi
    if is_zwrt_build; then
        if [ -d "$BUILD_DIR/package" ]; then
            find "$BUILD_DIR/package" -mindepth 1 -maxdepth 3 -name "luci-theme-*" ! -name "luci-theme-vantage" -prune -exec rm -rf -- {} +
        fi
        if [ -d "$BUILD_DIR/target/linux/zte/image" ]; then
            find "$BUILD_DIR/target/linux/zte/image" -maxdepth 2 -type f -name "*.mk" \
                -exec sed -i -E 's/\bluci-theme-bootstrap[[:space:]]+luci-theme-design\b/luci-theme-vantage/g; s/\bluci-theme-(bootstrap|design)\b/luci-theme-vantage/g' {} +
        fi
        rm -f "$BUILD_DIR/target/linux/zte/zx279133/base-files/etc/uci-defaults/99-zx279133-theme"
    fi
    rm -rf "$dst_theme_path" "$dst_app_path" "$dst_data_path" "$dst_stun_path"
    mkdir -p "$BUILD_DIR/feeds/luci/themes" "$BUILD_DIR/feeds/luci/applications"
    mv "$tmp_dir/packages/luci-theme-maofan" "$dst_theme_path"
    mv "$tmp_dir/packages/luci-app-maofan" "$dst_app_path"
    mv "$tmp_dir/packages/maofan-data" "$dst_data_path"
    mv "$tmp_dir/packages/maofan-stun" "$dst_stun_path"

    # 上游仓库将 root/etc/init.d/maofan-collector 记录为 100644，而包内安装用的是
    # $(CP) ./root/.（保留源权限），因此源码构建出的 ipk 里该脚本不可执行，
    # procd 报 Permission denied、采集器既不启动也不开机自启，看板全部统计失效。
    # 官方 release ipk 由 scripts/build-ipk.py 修正过权限，源码构建需自行补齐。
    chmod 755 "$dst_data_path/root/etc/init.d/maofan-collector"
    if [ ! -x "$dst_data_path/root/etc/init.d/maofan-collector" ]; then
        echo "错误：maofan-collector 启动脚本不可执行" >&2
        exit 1
    fi
    rm -rf "$tmp_dir"

    echo "MaoFan 主题和仪表盘更新完成"
}
