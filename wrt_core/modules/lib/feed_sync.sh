#!/usr/bin/env bash
# 外部 feed 软件包同步辅助。

sync_sparse_packages_to_feed_dir() {
    local repo_url="$1"
    local repo_branch="$2"
    local target_dir="$3"
    local repo_label="$4"
    shift 4

    local packages=("$@")
    local tmp_dir
    local missing_packages=()
    local clone_args=(clone --depth 1 --filter=blob:none --sparse)
    local pkg
    local target_pkg

    tmp_dir=$(mktemp -d) || return 1

    if [ -n "$repo_branch" ]; then
        clone_args+=(-b "$repo_branch")
    fi

    clone_args+=("$repo_url" "$tmp_dir")

    echo "正在从 $repo_label 稀疏同步指定目录..."
    if ! git_retry "${clone_args[@]}"; then
        echo "错误：从 $repo_url 拉取仓库骨架失败" >&2
        rm -rf "$tmp_dir"
        return 1
    fi

    if ! git_retry -C "$tmp_dir" sparse-checkout set "${packages[@]}"; then
        echo "错误：配置 $repo_label 稀疏检出目录失败" >&2
        rm -rf "$tmp_dir"
        return 1
    fi

    for pkg in "${packages[@]}"; do
        if [ -d "$tmp_dir/$pkg" ]; then
            target_pkg="$target_dir/$pkg"
            if ! mkdir -p "$(dirname "$target_pkg")" || ! rm -rf "$target_pkg" || ! mv "$tmp_dir/$pkg" "$target_pkg"; then
                echo "错误：无法将 $repo_label 的 $pkg 移动到 $target_pkg" >&2
                rm -rf "$tmp_dir"
                return 1
            fi
        else
            missing_packages+=("$pkg")
        fi
    done

    rm -rf "$tmp_dir"

    if [ ${#missing_packages[@]} -ne 0 ]; then
        printf '错误：%s 仓库缺少以下必要目录：\n' "$repo_label" >&2
        printf '  - %s\n' "${missing_packages[@]}" >&2
        return 1
    fi
}

resolve_latest_stable_release_version() {
    local repository="$1"
    local latest_url="https://github.com/${repository}/releases/latest"
    local effective_url
    local version

    if [[ ! "$repository" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
        printf '错误：非法 GitHub 仓库标识：%s\n' "$repository" >&2
        return 1
    fi

    if ! effective_url=$(curl_retry -fsSL -o /dev/null -w '%{url_effective}' "$latest_url"); then
        printf '错误：无法获取 %s 的最新正式版本\n' "$repository" >&2
        return 1
    fi

    # GitHub 的 /releases/latest 排除草稿与预发布；再用严格语义化版本拒绝异常标签。
    if [[ ! "$effective_url" =~ ^https://github\.com/[^/]+/[^/]+/releases/tag/v([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
        printf '错误：无法从 GitHub 正式版本地址解析稳定版本：%s\n' "$effective_url" >&2
        return 1
    fi

    version="${BASH_REMATCH[1]}"
    printf '%s\n' "$version"
}

sync_repo_root_package_to_feed_dir() {
    local repo_url="$1"
    local repo_branch="$2"
    local target_dir="$3"
    local repo_label="$4"
    local package_name="$5"
    local keep_git="${6:-0}"
    local tmp_dir
    local clone_args=(clone --depth 1)
    if [[ "$keep_git" != "1" ]]; then
        clone_args+=(--filter=blob:none)
    fi

    tmp_dir=$(mktemp -d) || return 1

    if [ -n "$repo_branch" ]; then
        clone_args+=(-b "$repo_branch")
    fi

    clone_args+=("$repo_url" "$tmp_dir")

    echo "正在从 $repo_label 同步单包仓库..."
    if ! git_retry "${clone_args[@]}"; then
        echo "错误：从 $repo_url 克隆 $repo_label 失败" >&2
        rm -rf "$tmp_dir"
        return 1
    fi

    if [ ! -f "$tmp_dir/Makefile" ]; then
        echo "错误：$repo_label 仓库根目录缺少 OpenWrt 软件包 Makefile" >&2
        rm -rf "$tmp_dir"
        return 1
    fi

    if [[ "$keep_git" != "1" ]]; then
        rm -rf "$tmp_dir/.git"
    fi
    rm -rf "$target_dir/$package_name"

    if ! mv "$tmp_dir" "$target_dir/$package_name"; then
        echo "错误：无法将 $repo_label 移动到 $target_dir/$package_name" >&2
        rm -rf "$tmp_dir"
        return 1
    fi
}
