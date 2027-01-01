#!/bin/bash
# Runs on the publish runner only. Never overwrite a published asset.
set -euo pipefail
tag="${GITHUB_REF_NAME:?missing tag}"
version=$(python3 Packaging/release.py "$tag")
asset="ScreenHiDPI-$version-universal.dmg"
commit=$(git rev-parse HEAD)
git merge-base --is-ancestor "$commit" origin/main || {
  echo "Release tag must point to a commit on main." >&2
  exit 1
}
test "$commit" = "$(git rev-parse "refs/tags/$tag^{commit}")"
(cd dist && sha256sum --check --strict "$asset.sha256")

# Work on the latest main so a late job cannot silently roll back a newer Cask.
git switch --create release-sync origin/main
if gh release view "$tag" --json isDraft > dist/status.json; then
  # A previous attempt may have published the DMG but failed to push the Cask.
  # A rebuilt disk image need not be byte-for-byte identical.
  jq -e '.isDraft == false' dist/status.json >/dev/null
  gh release download "$tag" --dir published --pattern "$asset" --pattern "$asset.sha256"
  python3 Packaging/release.py "$tag" --prepare published
else
  python3 Packaging/release.py "$tag" --prepare dist
  ruby -c Casks/screenhidpi.rb
  {
    echo "适用于 macOS 13 及以上，Apple 芯片和 Intel Mac 共用一个安装包。"
    echo
    echo "[下载通用 DMG](https://github.com/$GITHUB_REPOSITORY/releases/download/$tag/$asset) · [安装说明](https://github.com/$GITHUB_REPOSITORY#readme)"
    echo
    echo '打开 DMG 后将 ScreenHiDPI 拖入「应用程序」，从菜单栏的 **2×** 选择外接屏模式。'
    echo '此版本采用临时签名，未经 Apple 公证。首次打开前请核对来源与校验值，详见 [Apple 官方说明](https://support.apple.com/zh-cn/102445)。'
    echo
    echo '**SHA-256**'
    echo
    echo '~~~text'
    cat "dist/$asset.sha256"
    echo '~~~'
  } > dist/notes.md
  gh release create "$tag" "dist/$asset" "dist/$asset.sha256" --verify-tag --latest \
    --title "ScreenHiDPI $tag · macOS 通用安装包" --notes-file dist/notes.md
fi

git add -- Casks/screenhidpi.rb README.md README.en.md
if ! git diff --cached --quiet; then
  git diff --cached --check
  git config user.name 'github-actions[bot]'
  git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
  git commit -m "Update Homebrew and download links for $tag"
  git push origin HEAD:main
fi
