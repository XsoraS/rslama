#!/usr/bin/env bash
set -euo pipefail

die() { printf '%s\n' "$*" >&2; exit 1; }
case "$(uname -s)/$(uname -m)" in
    Linux/x86_64) platform=linux-x64 ;;
    Darwin/arm64) platform=macos-arm64 ;;
    *) die "No binary release for $(uname -sm)." ;;
esac
packages=
if (( $# )); then
    [[ $# == 2 && $1 == --package-dir && -d $2 ]] || die "Usage: install.sh [--package-dir DIRECTORY]"
    packages=$(cd "$2" && pwd -P)
fi
command -v perl >/dev/null && perl -MJSON::PP -MDigest::SHA -e 1 || die "The installer requires Perl with JSON::PP and Digest::SHA."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
api=https://api.github.com/repos/XsoraS
bin=${RSLAMA_INSTALL_DIR:-"$HOME/.local/bin"}
share=${XDG_DATA_HOME:-"$HOME/.local/share"}
[[ $bin == /* && $share == /* ]] || die "Installation directories must be absolute paths."

auth=()
if [[ -n ${GH_TOKEN:-${GITHUB_TOKEN:-}} ]]; then
    printf 'Authorization: Bearer %s\n' "${GH_TOKEN:-$GITHUB_TOKEN}" > "$tmp/auth"
    auth=(-H "@$tmp/auth")
fi
# The optional-array expansion also works with nounset on macOS Bash 3.2.
fetch() { curl -fsSL --retry 2 --connect-timeout 15 --max-time 180 -A rslama-installer ${auth[@]+"${auth[@]}"} "$@"; }

list_packages() {
    local repo=$1 product=$2 page=1 file version tag
    if [[ -n $packages ]]; then
        for file in "$packages/$product"-v*-"$platform.tar.gz"; do
            [[ -f $file ]] || continue
            tag=${file##*/}; version=${tag#"$product-v"}; version=${version%"-$platform.tar.gz"}
            if [[ $version =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
                printf '%s\n' "$version"
            fi
        done
        return 0
    fi
    while :; do
        fetch -H 'Accept: application/vnd.github+json' "$api/$repo/releases?per_page=100&page=$page" -o "$tmp/page.json" ||
            die "Cannot read XsoraS/$repo releases. Private releases require GH_TOKEN or GITHUB_TOKEN with read access."
        perl -MJSON::PP -e '
            my ($file,$product,$platform,$marker)=@ARGV;
            open my $in, "<", $file or die $!;
            my $releases=decode_json(do {local $/; <$in>});
            for my $r (@$releases) {
                next if $r->{draft} || $r->{prerelease};
                next unless ($r->{tag_name}//"") =~ /^v?((?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*))$/;
                my $v=$1;
                for my $name ("$product-v$v-$platform.tar.gz","$product-$platform.tar.gz") {
                    my ($a)=grep {$_->{name} eq $name && $_->{state} eq "uploaded" && $_->{size}>0} @{$r->{assets}};
                    next unless $a;
                    print join("\t",$v,$a->{id},$a->{size},$a->{digest}//"-"),"\n";
                    last;
                }
            }
            if (@$releases == 100) { open my $more, ">", $marker or die $! }
        ' "$tmp/page.json" "$product" "$platform" "$tmp/more"
        [[ -f $tmp/more ]] || break
        rm "$tmp/more"; page=$((page+1))
    done
}
list_packages rslama rslama > "$tmp/client"
list_packages llama.rs llama-rs > "$tmp/engine"
version=$(awk 'FILENAME==ARGV[1] {client[$1]=1; next} $1 in client {print $1}' "$tmp/client" "$tmp/engine" |
    LC_ALL=C sort -t. -k1,1nr -k2,2nr -k3,3nr | sed -n '1p')
[[ -n $version ]] || die "No shared stable version has both $platform packages in XsoraS/rslama and XsoraS/llama.rs."
printf 'Installing rslama and llama-rs v%s from %s\n' "$version" "${packages:-GitHub Releases}"

get_archive() {
    local repo=$1 product=$2 index=$3 dest=$4 id size digest
    if [[ -n $packages ]]; then
        cp "$packages/$product-v$version-$platform.tar.gz" "$dest"
        return
    fi
    read -r _ id size digest < <(awk -v v="$version" '$1==v {print; exit}' "$index")
    [[ $id =~ ^[0-9]+$ ]] || die 'Invalid GitHub asset ID.'
    fetch -H 'Accept: application/octet-stream' "$api/$repo/releases/assets/$id" -o "$dest"
    [[ $(wc -c < "$dest") -eq $size ]] || die "Incomplete $product download."
    if [[ $digest != - ]]; then
        local sha
        sha=$(perl -MDigest::SHA -e 'open my $f,"<",$ARGV[0] or die $!; binmode $f; print Digest::SHA->new(256)->addfile($f)->hexdigest' "$dest")
        [[ $digest == "sha256:$sha" ]] || die "Release checksum mismatch for $product."
    fi
}
get_archive rslama rslama "$tmp/client" "$tmp/client.tgz"
get_archive llama.rs llama-rs "$tmp/engine" "$tmp/engine.tgz"
tar -tzf "$tmp/client.tgz" > "$tmp/client.list"
tar -tzf "$tmp/engine.tgz" > "$tmp/engine.list"
extract_member() {
    local archive=$1 name=$2 dest=$3 member
    member=$(awk -v n="$name" '$0==n || $0=="./" n { print; count++ } END { if (count!=1) exit 1 }' "$tmp/$archive.list") ||
        die "Missing or duplicate member $name in $archive."
    tar -xOzf "$tmp/$archive.tgz" "$member" > "$dest"
    [[ -s $dest ]] || die "Empty archive member $name."
}
extract_member engine llama-rs "$tmp/llama-rs"
extract_member client rslama "$tmp/rslama"
extract_member client rslama-app "$tmp/rslama-app"
files=("$tmp/llama-rs" "$bin/llama-rs" 755 "$tmp/rslama" "$bin/rslama" 755 "$tmp/rslama-app" "$bin/rslama-app" 755)
if [[ $platform == linux-x64 ]]; then
    icon=rslama
    for name in assets/rslama-logo.png rslama-logo.png; do
        if grep -Fxq "$name" "$tmp/client.list" || grep -Fxq "./$name" "$tmp/client.list"; then
            extract_member client "$name" "$tmp/icon.png"
            icon="$share/icons/rslama.png"
            files+=("$tmp/icon.png" "$icon" 644)
            break
        fi
    done
    desktop_exec=$(printf '%s' "$bin/rslama-app" | sed 's/[\\"$`]/\\&/g; s/%/%%/g; s/\\/\\\\/g')
    printf '[Desktop Entry]\nType=Application\nName=rslama\nExec="%s"\nIcon=%s\nTerminal=false\nCategories=Development;Utility;\n' "$desktop_exec" "$icon" > "$tmp/launcher"
    files+=("$tmp/launcher" "$share/applications/rslama.desktop" 644)
fi

# Stage replacements beside their destinations so each rename is atomic across filesystems.
mkdir -p "$bin"
perl -MFcntl=:flock -MFile::Basename=dirname -MFile::Path=make_path -MFile::Temp=tempfile -MFile::Copy=copy -e '
    use strict; use warnings;
    open my $lock, ">>", shift or die $!;
    flock($lock,LOCK_EX|LOCK_NB) or die "Another installation is running.\n";
    my (@done,@temp);
    eval {
        local $SIG{INT}=local $SIG{TERM}=sub { die "Installation interrupted\n" };
        while (@ARGV) {
            my ($src,$dst,$mode)=splice(@ARGV,0,3);
            my $dir=dirname($dst);
            make_path($dir);
            my ($fh,$new)=tempfile(".rslama-XXXXXXXX",DIR=>$dir);
            push @temp,$new; close $fh or die $!;
            copy($src,$new) or die "Cannot stage $dst: $!";
            chmod(oct($mode),$new) or die $!;
            my $old;
            if (-e $dst || -l $dst) {
                die "Expected a file at $dst" if -d $dst;
                $old="$new.old";
                link($dst,$old) or die "Cannot back up $dst: $!";
                push @temp,$old;
            }
            rename($new,$dst) or die "Cannot install $dst: $!";
            push @done,[$dst,$old];
        }
        1;
    } or do {
        my $err=$@;
        for (reverse @done) {
            my ($dst,$old)=@$_;
            if (defined $old) { rename($old,$dst) or die "Could not restore $old: $!" }
            else { unlink($dst) or die $! }
        }
        unlink @temp;
        die $err;
    };
    unlink @temp;
' "$bin/.rslama-install.lock" "${files[@]}"
printf 'Installed v%s in %s. Launch "%s/rslama-app".\n' "$version" "$bin" "$bin"
case ":${PATH:-}:" in *":$bin:"*) ;; *) printf 'For the CLI, add %s to your PATH.\n' "$bin";; esac
