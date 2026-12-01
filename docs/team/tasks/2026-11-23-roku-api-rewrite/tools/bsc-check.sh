#!/usr/bin/env bash
# Static check of the Roku app with brighterscript 0.73 (from another Tulix repo's
# node_modules), on a FRESH copy under the bsconfig folder with a relative rootDir
# (KB bsc-zero-errors-can-mean-zero-files-checked: an absolute rootDir on another
# drive matched 0 files and reported 0 errors).
#   bash bsc-check.sh <repo> <workdir> [plant]
# "plant" adds a file with two known errors, to prove the run really checks files.
set -u
repo="$1"; work="$2"; plant="${3:-}"
bsc="/d/Tulix/fndtv_roku/node_modules/brighterscript/dist/cli.js"
rm -rf "$work/proj"; mkdir -p "$work/proj"
cp -r "$repo/manifest" "$repo/source" "$repo/components" "$work/proj/"
if [ "$plant" = "plant" ]; then
  cat > "$work/proj/source/ZzPlant.brs" <<'EOF'
sub zzPlant()
    x = zzNoSuchFunction(1)
    run = 2
end sub
EOF
fi
cat > "$work/bsconfig.json" <<'EOF'
{ "rootDir": "proj", "files": ["manifest", "source/**/*.brs", "components/**/*.brs", "components/**/*.xml"], "createPackage": false, "retainStagingDir": false }
EOF
cd "$work" && node "$bsc" --project bsconfig.json 2>&1 | tail -60
echo "files in copy: $(find proj -name '*.brs' -o -name '*.xml' | wc -l)"
