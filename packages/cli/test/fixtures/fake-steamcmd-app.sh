#!/bin/sh
# a fake steamcmd for the game-download tests. it records argv, honours +force_install_dir, and
# answers +app_update or +app_info_print.
#
# FAKE_APP_STATE an error state code. FAKE_UP_TO_DATE a tree that needs no transfer
# FAKE_LOGIN_FAIL one of steam's login failure strings. FAKE_EXIT the exit code
# FAKE_APP_INFO a file +app_info_print prints in place of the built-in app info

PATH="/usr/bin:/bin:$PATH"

[ -n "$HOME" ] && mkdir -p "$HOME" && printf '%s\n' "$*" > "$HOME/argv.txt"

if [ -n "$FAKE_BOOTSTRAP_FAIL" ]; then
  mkdir -p "$HOME/Steam/logs"
  {
    printf '[2026-10-31 12:00:00] Downloading manifest: https://client-update.akamai.steamstatic.com/x\n'
    printf '[2026-10-31 12:00:20] Manifest download: failed, 0 bytes\n'
  } > "$HOME/Steam/logs/bootstrap_log.txt"
  printf 'ILocalize::AddFile() failed to load file "public/steambootstrapper_english.txt".\n'
  printf '[  0%%] Checking for available update...\n[----] Verifying installation...\n'
  printf '[  0%%] Downloading Update...\n[  0%%] Checking for available update...\n'
  printf '[----] !!! Fatal Error: Steamcmd needs to be online to update.\t'
  printf ' Please confirm your network connection and try again.\n'
  exit "${FAKE_EXIT:-1}"
fi

if [ -n "$FAKE_STEAM_TIMEOUT" ]; then
  printf 'Logging in user "tester" [U:1:48626632] to Steam Public...OK\n'
  printf 'Waiting for client config...ERROR! Info request for AppId 7 returned error Timeout.\n'
  printf 'OK\nERROR! Failed to load platform info\n'
  exit "${FAKE_EXIT:-1}"
fi

# an account's login failure, so the anonymous login gamecrate reads app info with still succeeds
case " $* " in *" +login anonymous "*) anonymous=1 ;; *) anonymous="" ;; esac
if [ -n "$FAKE_LOGIN_FAIL" ] && [ -z "$anonymous" ]; then
  printf 'Logging in user "tester" to Steam Public...\n%s\n' "$FAKE_LOGIN_FAIL"
  exit "${FAKE_EXIT:-1}"
fi

# +runscript replaces argv with the file's own lines, the way steamcmd does. the copy and the mode
# are for the tests that prove a password never reaches the argv above
script=""; prev=""
for a in "$@"; do [ "$prev" = "+runscript" ] && script="$a"; prev="$a"; done
if [ -n "$script" ]; then
  [ -r "$script" ] || { printf 'FAKE: cannot read runscript %s\n' "$script" >&2; exit 64; }
  cp "$script" "$HOME/runscript.txt"
  stat -c %a "$script" > "$HOME/runscript.mode"
  eval "set -- $(sed 's/^/+/' "$script" | tr '\n' ' ')"
fi

appid=""
install=""
update=""
info=""
while [ $# -gt 0 ]; do
  case "$1" in
    +force_install_dir) install="$2"; shift 2 ;;
    +app_update) update="$2"; appid="$2"; shift 2 ;;
    +app_info_print) info="$2"; appid="$2"; shift 2 ;;
    *) shift ;;
  esac
done

if [ -n "$info" ] && [ -n "$FAKE_APP_INFO" ]; then
  printf 'AppID : %s, change number : 1\n' "$appid"
  cat "$FAKE_APP_INFO"
  exit "${FAKE_EXIT:-0}"
fi

if [ -n "$info" ]; then
  # public first and on purpose: a parser that takes the first buildid it sees reads 111 here
  cat <<EOF
"$appid"
{
  "depots"
  {
    "branches"
    {
      "public"
      {
        "buildid"  "111"
        "timeupdated"  "1750000000"
      }
      "1.5"
      {
        "buildid"  "222"
        "timeupdated"  "1750000001"
      }
      "unstable"
      {
        "buildid"  "333"
        "pwdrequired"  "1"
      }
    }
  }
}
EOF
  exit "${FAKE_EXIT:-0}"
fi

if [ -n "$update" ]; then
  if [ -z "$install" ]; then
    printf 'FAKE: no +force_install_dir, refusing to guess a layout\n' >&2
    exit 64
  fi
  if [ -n "$FAKE_REDIST" ]; then
    # steamcmd reports the shared redistributables under their own appid, before the game's line
    printf "Success! App '1007' fully installed.\n"
  fi
  if [ -n "$FAKE_APP_STATE" ]; then
    printf "Error! App '%s' state is %s after update job.\n" "$appid" "$FAKE_APP_STATE"
    exit "${FAKE_EXIT:-1}"
  fi
  if [ -n "$FAKE_UP_TO_DATE" ]; then
    # steam writes nothing when the tree is already current, it only says so
    printf "Success! App '%s' already up to date.\n" "$appid"
    exit "${FAKE_EXIT:-0}"
  fi
  mkdir -p "$install"
  printf '1.6.4871 rev598\n' > "$install/Version.txt"
  printf "Success! App '%s' fully installed.\n" "$appid"
fi

exit "${FAKE_EXIT:-0}"
