#!/bin/sh
# install.sh と uninstall.sh の自己テスト。本物の ~/.claude には触れない。
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fails=0
check() {
  if [ "$2" -eq 0 ]; then
    echo "  ok   $1"
  else
    echo "  FAIL $1"
    fails=$((fails + 1))
  fi
}

export HOME="$tmp/home"
export CLAUDE_CONFIG_DIR="$tmp/cfg"
dest="$tmp/dest"
mkdir -p "$HOME" "$dest"
inst() { "$here/install.sh" --dest "$dest" "$@"; }
uninst() { "$here/uninstall.sh" --dest "$dest" "$@"; }

# 張る先にあらかじめ置く実ディレクトリ、他所を指すリンク、このリポジトリに無いスキルのリンク、
# このリポジトリの消えたスキルを指す切れたリンク
mkdir "$dest/grilling"
ln -s "$tmp" "$dest/prototype"
mkdir -p "$tmp/elsewhere/skills/task-workflow"
ln -s "$tmp/elsewhere" "$dest/wizard"
ln -s "$tmp/elsewhere/skills/task-workflow" "$dest/task-workflow"
ln -s "$here/skills/retrospect" "$dest/retrospect"

inst >"$tmp/out" 2>"$tmp/err"
check "全件で張る: 終了コード 0" $?
[ "$(readlink "$dest/code-review")" = "$here/skills/code-review" ]
check "全件で張る: このリポジトリのスキルが張られる" $?
[ ! -e "$dest/retrospect" ] && [ ! -L "$dest/retrospect" ]
check "全件で張る: このリポジトリを指す切れたリンクが消える" $?
[ "$(readlink "$dest/task-workflow")" = "$tmp/elsewhere/skills/task-workflow" ]
check "全件で張る: このリポジトリに無いスキルのリンクは残る" $?

uninst >"$tmp/out" 2>"$tmp/err"
check "全件で外す: 終了コード 0" $?
left=$(find "$dest" -type l -exec readlink {} \; | grep -c "^$here/" || true)
check "全件で外す: このリポジトリを指すリンクが残らない" "$left"
[ -d "$dest/grilling" ] && [ ! -L "$dest/grilling" ]
check "実ディレクトリが残る" $?
[ "$(readlink "$dest/prototype")" = "$tmp" ] && [ "$(readlink "$dest/wizard")" = "$tmp/elsewhere" ] \
  && [ "$(readlink "$dest/task-workflow")" = "$tmp/elsewhere/skills/task-workflow" ]
check "他所を指すリンクが残る" $?
grep -q "skipped grilling" "$tmp/err" && grep -q "skipped prototype" "$tmp/err"
check "残したものは警告される" $?

rm -rf "$dest"
mkdir "$dest"
inst >/dev/null 2>&1
uninst prototype >"$tmp/out" 2>"$tmp/err"
[ ! -e "$dest/prototype" ] && [ -L "$dest/code-review" ] && [ -L "$dest/grilling" ]
check "名前を渡すとそのスキルだけ消える" $?

# 依存（REQUIRES）の検査は、依存元と依存先だけを置いた写しのリポジトリで確かめる
# （本物の skills/ に依存の組があるかどうかに左右されないため）
mini="$tmp/mini"
mkdir -p "$mini/scripts" "$mini/skills/needs-dep" "$mini/skills/dep"
cp "$here/install.sh" "$here/uninstall.sh" "$mini/"
cp "$here/scripts/links.sh" "$mini/scripts/"
printf '%s\n' dep >"$mini/skills/needs-dep/REQUIRES"
minst() { "$mini/install.sh" --dest "$dest" "$@"; }
muninst() { "$mini/uninstall.sh" --dest "$dest" "$@"; }

rm -rf "$dest"
mkdir "$dest"
minst >/dev/null 2>&1
muninst dep >"$tmp/out" 2>"$tmp/err"
[ ! -e "$dest/dep" ] && [ -L "$dest/needs-dep" ]
check "依存先を名前で外せる" $?
grep -q "warning: needs-dep は dep に依存" "$tmp/err"
check "依存元が残るときに警告が出る" $?

rm -rf "$dest"
mkdir "$dest"
minst >/dev/null 2>&1
muninst needs-dep dep >"$tmp/out" 2>"$tmp/err"
! grep -q "warning: needs-dep" "$tmp/err"
check "依存元も一緒に外せば、その依存元の警告は出ない" $?

[ "$fails" -eq 0 ] || { echo "$fails 件落ちた"; exit 1; }
