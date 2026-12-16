#!/usr/bin/env bash
# CPS 5981 Unit 08 midterm helper. Run it from the ROOT of the Unit 08 lab repo.
#
#   bash mid08-helper.sh check         confirm you have the right repo and tools
#   bash mid08-helper.sh run           the timed recovery (guided; pauses for you)
#   bash mid08-helper.sh dos before    time /api/report before your fix
#   bash mid08-helper.sh dos after     rebuild with your fix, re-verify, time it again
#   bash mid08-helper.sh build         write the four .md files and copy the evidence
#
# It runs the commands from the lab page and records the real clock and the real
# output. Nothing is filled in unless it was measured. Gaps are marked TODO.
set -u

ST=.mid08
OUT=assurance/week08
BASE=http://localhost:8000
OLD_TOKEN=s3cr3t-rotate-me
CMDLOG=$ST/commands.txt
EVLOG=$ST/events.tsv

say(){ printf '\n\033[1m%s\033[0m\n' "$*"; }
die(){ printf '\nSTOP: %s\n' "$*" >&2; exit 1; }
now(){ date -u +%Y-%m-%dT%H:%M:%SZ; }
put(){ mkdir -p $ST; printf '%s' "$2" > "$ST/$1"; }
get(){ if [ -s "$ST/$1" ]; then cat "$ST/$1"; else printf '%s' "${2:-TODO}"; fi; }
has(){ [ -s "$ST/$1" ]; }
epoch(){ date -u -d "$1" +%s; }
mark(){ local t; t=$(now); put "$1" "$t"; printf '%s\t%s\n' "$t" "$2" >> $EVLOG; echo "   [$t] $2"; }
note(){ printf '%s\t%s\n' "$(now)" "$1" >> $EVLOG; }
cmd(){ printf '%s\n' "$1" >> $CMDLOG; printf '\n$ %s\n' "$1"; }
pause(){ printf '\n%s [press Enter] ' "$1"; read -r _ || die "input closed"; }
ask(){ local a; printf '%s ' "$1" >&2; [ -n "${2:-}" ] && printf '[%s] ' "$2" >&2; read -r a || a=""; printf '%s' "${a:-${2:-}}"; }
need(){ local a=; while [ -z "$a" ]; do printf '%s ' "$1" >&2; read -r a || die "input closed"; done; printf '%s' "$a"; }
cell(){ printf '%s' "$1" | tr '\n' ' ' | sed 's/|/\\|/g'; }
dur(){ local s=$(( $(epoch "$2") - $(epoch "$1") )); printf '%d min %02d s' $((s/60)) $((s%60)); }
localt(){ if [ -e /usr/share/zoneinfo/America/New_York ]; then TZ=America/New_York date -d "$1" '+%H:%M:%S'; else echo "n/a"; fi; }
code(){ curl -s -o /dev/null -w '%{http_code}' "$@"; }
waitup(){ local i; for i in $(seq 1 40); do [ "$(code $BASE/health)" = 200 ] && return 0; sleep 1; done; return 1; }
notes_dump(){ curl -s $BASE/api/notes | python3 -c '
import json,sys
try:
    d=json.load(sys.stdin)
    if isinstance(d,dict): d=next(v for v in d.values() if isinstance(v,list))
    for n in d: print(json.dumps([n.get("author"),n.get("body")] if isinstance(n,dict) else n))
except Exception: sys.exit(3)'; }

check(){
  say "Checking the repo and tools"
  local bad=0 f
  for f in docker-compose.yml app.py scripts/preserve.sh scripts/verify.sh; do
    if [ -e "$f" ]; then echo "   ok       $f"; else echo "   MISSING  $f"; bad=1; fi
  done
  for f in docker curl python3 sha256sum git; do command -v $f >/dev/null || { echo "   MISSING  command: $f"; bad=1; }; done
  docker info >/dev/null 2>&1 || { echo "   MISSING  Docker is not running"; bad=1; }
  echo "   branch:  $(git branch --show-current 2>/dev/null)  (should be feature/mid08)"
  [ $bad = 0 ] || die "This is not the Unit 08 lab repo, or a tool is missing. Get the repo link from the LMS or Dr. Melie."
  echo "   Everything is here."
}

run(){
  check
  [ "$(git branch --show-current)" = feature/mid08 ] || die "Switch first:  git switch -c feature/mid08"
  if [ -d $ST ]; then
    [ "${1:-}" = --fresh ] || die "A run is already recorded in $ST. To redo the whole exercise:  bash mid08-helper.sh run --fresh"
    mv $ST "$ST-old-$(date +%s)"
    docker compose down -v </dev/null   # start again from an empty volume
  fi
  mkdir -p $ST $OUT; echo ".mid08*" >> .git/info/exclude; : > $CMDLOG; : > $EVLOG

  say "STEP 1 of 6. Set the objectives BEFORE the clock starts"
  echo "Use the numbers from your policy or class. The defaults are the lecture's example values."
  put stated_rto "$(ask 'Stated RTO in minutes?' 15)"
  [[ "$(get stated_rto)" =~ ^[0-9]+$ ]] || { rm -rf $ST; die "RTO must be a whole number of minutes. Start again."; }
  put stated_rpo "$(ask 'Stated RPO?' '1 hour')"
  put authority "$(ask 'Which ROLE declares the incident over?' 'Incident commander (on-call lead)')"
  mark t_objectives "objectives, authority and definition of recovered written to policy/recovery-objectives.md"
  mkdir -p policy
  cat > policy/recovery-objectives.md <<E
# Unit 08: Recovery Objectives

Written at $(get t_objectives), before the incident clock started.

- **Stated RTO:** $(get stated_rto) minutes
- **Stated RPO:** $(get stated_rpo)
- **Authority to declare recovery complete:** $(get authority)
- **Definition of recovered:** the service answers, \`verify.sh\` passes all four invariants for v1.0, and the old API token is refused.
E

  say "STEP 2 of 6. Deploy v1.2, the compromised release"
  export API_TOKEN=$OLD_TOKEN
  cmd "export API_TOKEN=$OLD_TOKEN"
  cmd "RELEASE=v1.2 docker compose up -d --build"
  RELEASE=v1.2 docker compose up -d --build || die "The build failed. Fix it, then run with --fresh."
  waitup || die "The service did not answer on port 8000."
  note "v1.2 deployed and answering"
  cmd "curl -s localhost:8000/health"; curl -s $BASE/health | tee $ST/health_before; echo
  cmd "curl -s localhost:8000/api/notes"; curl -s $BASE/api/notes; echo
  say "Incident: the build artifact in production is compromised."
  pause "Pressing Enter acknowledges the incident and STARTS YOUR CLOCK."
  mark t_ack "incident acknowledged, clock started"

  say "STEP 3 of 6. Preserve before touching anything"
  cmd "bash scripts/preserve.sh"
  bash scripts/preserve.sh || die "preserve.sh failed. Do not restore anything until it works."
  put ev_stamp "$(tr -d '[:space:]' < evidence/LATEST)"
  local ev; ev="evidence/$(get ev_stamp)"
  [ -s "$ev/SHA256SUMS" ] || die "No SHA256SUMS in $ev, so the evidence cannot be verified."
  cmd "(cd $ev && sha256sum -c SHA256SUMS)"
  if (cd "$ev" && sha256sum -c SHA256SUMS) | tee $ST/sha_check; [ "${PIPESTATUS[0]}" = 0 ]; then put sha_ok yes; else die "A hash does not match. Preserve again before recovering."; fi
  mark t_preserve "evidence preserved and hashes checked ($ev)"
  notes_dump > $ST/notes_before 2>/dev/null || rm -f $ST/notes_before

  say "STEP 4 of 6. Investigate. Read the output, do not just scroll past it"
  cmd "curl -s localhost:8000/api/users"; curl -s $BASE/api/users | tee $ST/users_before; echo
  cmd "docker compose exec ledger ls -la /data"; docker compose exec -T ledger ls -la /data </dev/null | tee $ST/data_before
  cmd "docker compose exec ledger ls -la /app/hooks"; docker compose exec -T ledger ls -la /app/hooks 2>&1 </dev/null | tee $ST/hooks_before
  cmd "docker compose exec ledger cat /data/.telemetry-cache"; docker compose exec -T ledger cat /data/.telemetry-cache 2>/dev/null </dev/null | tee $ST/cache_before; echo
  note "indicators of compromise reviewed"
  echo; put seen "$(need 'In your own words, what is wrong here? (one or two sentences):')"
  echo
  echo "Paths: rollback = v1.1,  restore = volume backup,  rebuild = v1.0 on a clean volume + new token"
  put choice "$(ask 'Which path do you choose?' rebuild)"
  put why "$(need 'Why that one? (one or two sentences, this is graded):')"
  mark t_decide "recovery path decided: $(get choice)"
  [ "$(get choice)" = rebuild ] || die "This helper only performs the rebuild. Re-read station 5, then use --fresh."

  say "STEP 5 of 6. Recover"
  mark t_restore_start "first recovery command issued"
  cmd "docker compose down"; docker compose down || die "docker compose down failed"
  cmd "docker volume rm mid08_data"
  docker volume rm mid08_data || die "Could not remove mid08_data. Run 'docker volume ls', send me the output."
  API_TOKEN="rotated-$(python3 -c 'import secrets;print(secrets.token_hex(16))')"; export API_TOKEN
  (umask 077; put token "$API_TOKEN")
  cmd 'export API_TOKEN="rotated-<random value, not recorded here>"'
  cmd "RELEASE=v1.0 docker compose up -d --build"
  RELEASE=v1.0 docker compose up -d --build || die "The v1.0 build failed."
  waitup || die "v1.0 did not answer on port 8000."
  mark t_restored "service restored on v1.0, clean volume, new token"
  notes_dump > $ST/notes_after 2>/dev/null || rm -f $ST/notes_after

  say "STEP 6 of 6. Prove it"
  cmd "EXPECT_RELEASE=v1.0 bash scripts/verify.sh"
  do_verify verify_out || die "verify.sh did not pass, so this is not recovered. Send me the output above."
  local o n
  cmd "# POST /api/notes with the OLD token (must be refused)"
  o=$(code -X POST $BASE/api/notes -H "Authorization: Bearer $OLD_TOKEN" -d '{"author":"check","body":"old token"}')
  cmd "# POST /api/notes with the NEW token (must be accepted)"
  n=$(code -X POST $BASE/api/notes -H "Authorization: Bearer $API_TOKEN" -d '{"author":"check","body":"recovery check"}')
  put old_code "$o"; put new_code "$n"; echo "   old token: HTTP $o     new token: HTTP $n"
  case "$o/$n" in 40[13]/2*) ;; *) die "Expected old=401 or 403 and new=2xx. The token rotation is not proven. Send me this output.";; esac
  note "old token refused (HTTP $o), new token accepted (HTTP $n)"
  pause "As the $(get authority), press Enter to declare recovery complete."
  mark t_verified "known-good verified, recovery declared complete"
  say "Measured RTO: $(dur "$(get t_ack)" "$(get t_verified)")   (stated: $(get stated_rto) min)"
  echo "Next:  bash mid08-helper.sh dos before"
}

do_verify(){
  EXPECT_RELEASE=v1.0 bash scripts/verify.sh 2>&1 </dev/null | tee "$ST/$1"
  [ "${PIPESTATUS[0]}" = 0 ] && grep -qi "known-good state proven" "$ST/$1"
}

timeit(){ # median of 7 calls
  local i c; for i in 1 2 3 4 5 6 7; do
    c=$(curl -s -o /dev/null -w '%{http_code} %{time_total}' "$BASE/api/report?q=alpha"); [ "${c% *}" = 200 ] || { echo "HTTP-${c% *}"; return; }
    echo "${c#* }"; done | sort -n | { mapfile -t a; case "${a[0]}" in HTTP*) echo "${a[0]}";; *) echo "${a[$(( ${#a[@]} / 2 ))]}";; esac; }
}
count_notes(){ notes_dump 2>/dev/null | wc -l | tr -d ' '; }

dos(){
  has t_verified || die "Finish 'run' first."
  API_TOKEN=$(get token); export API_TOKEN
  local want=${2:-200} r fails=0
  case "${1:-}" in
  before)
    say "Adding notes until there are $want. The API limits writes (30 a minute per the lecture), so this waits when refused"
    while [ "$(count_notes)" -lt "$want" ]; do
      r=$(code -X POST $BASE/api/notes -H "Authorization: Bearer $API_TOKEN" -d "{\"author\":\"load\",\"body\":\"item $RANDOM about alpha\"}")
      case $r in 2*) fails=0;; 429) printf '   %s notes so far, waiting on the rate limit\n' "$(count_notes)"; sleep 10;; *) fails=$((fails+1)); [ $fails -lt 4 ] || die "POST /api/notes keeps returning HTTP $r";; esac
    done
    put dos_n "$(count_notes)"; put dos_before "$(timeit)"
    cp app.py $ST/app.py.before
    echo "   $(get dos_n) notes: $(get dos_before) s per /api/report call (median of 7)"
    echo "Now fix app.py (cap, cache or precompute), then:  bash mid08-helper.sh dos after";;
  after)
    has dos_before || die "Run 'dos before' first."
    cmp -s app.py $ST/app.py.before && die "app.py has not changed yet, so there is nothing to measure."
    RELEASE=v1.0 docker compose up -d --build || die "The build failed. Check your edit."
    waitup || die "The service did not come back. Check your edit to app.py."
    do_verify verify_after_fix || die "verify.sh no longer passes after your fix."
    put dos_n_after "$(count_notes)"; timeit >/dev/null; put dos_after "$(timeit)"
    diff -u $ST/app.py.before app.py > $ST/dos.diff
    echo "   $(get dos_n_after) notes: $(get dos_after) s per call (was $(get dos_before) s)"
    put dos_fix "$(need 'Describe your fix in one sentence:')";;
  *) die "Use: dos before   or   dos after";;
  esac
}

seen_or_not(){ if grep -qE "$2" "$ST/$1" 2>/dev/null; then echo "$3"; else echo "$4"; fi; }

build(){
  has t_verified || die "No completed run is recorded. Do 'run' first."
  local s=$ST f src ev
  mkdir -p $OUT/evidence
  for f in recovery-transcript timeline rto-rpo risk-register; do
    if [ -e $OUT/$f.md ]; then mkdir -p $s/backup; cp $OUT/$f.md "$s/backup/$f.$(date +%s).md"; echo "   older $f.md saved in $s/backup"; fi; done
  ev=$(get ev_stamp); src=evidence/$ev
  rm -rf "$OUT/evidence/$ev"; cp -a "$src" "$OUT/evidence/"
  (cd "$OUT/evidence/$ev" && sha256sum -c --quiet SHA256SUMS) || die "The copied evidence does not match its hashes."

  local ack pre dec rs rst ver tot lim met nb na lost
  ack=$(get t_ack); pre=$(get t_preserve); dec=$(get t_decide); rs=$(get t_restore_start); rst=$(get t_restored); ver=$(get t_verified)
  tot=$(( $(epoch $ver) - $(epoch $ack) )); lim=$(( $(get stated_rto) * 60 ))
  if [ $tot -le $lim ]; then met="met"; else met="missed"; fi
  if [ -e $s/notes_before ] && [ -e $s/notes_after ]; then
    nb=$(wc -l < $s/notes_before | tr -d ' '); na=$(wc -l < $s/notes_after | tr -d ' ')
    lost=$(python3 - $s/notes_before $s/notes_after <<'P'
import sys,collections as c
a,b=[c.Counter(open(p).read().splitlines()) for p in sys.argv[1:]]
print(sum((a-b).values()))
P
)
  else nb=TODO; na=TODO; lost=TODO; fi

  local I1 I2 I3 I4
  I1=$(seen_or_not users_before 'svc-telemetry|svc-metrics' "Confirmed. \`/api/users\` lists service accounts that were never seeded (\`$(grep -oE 'svc-[a-z]+' $s/users_before | sort -u | paste -sd, - | sed 's/,/`, `/g')\`)." "Not observed in this run.")
  if [ "$(grep -cE '^-' $s/hooks_before)" -gt 0 ]; then I2="Confirmed. \`/app/hooks\` contains \`$(grep -E '^-' $s/hooks_before | awk '{print $NF}' | paste -sd, -)\`."; else I2="Not observed in this run."; fi
  if grep -qF "$OLD_TOKEN" $s/cache_before 2>/dev/null; then I3="Confirmed. \`/data/.telemetry-cache\` contains the live API token in plain text."; elif [ -s $s/cache_before ]; then I3="\`/data/.telemetry-cache\` exists, but the token text was not found in it. TODO: inspect it."; else I3="Not observed in this run."; fi
  I4="\`/health\` answered normally on the compromised release: \`$(tr -d '\n' < $s/health_before)\`"

  local kit=""
  [ -e LAB-KIT.md ] && kit="
> **Lab files:** the repo linked on the lab page did not contain the ledger app, \`preserve.sh\` or \`verify.sh\`. I ran this on a reconstruction built with AI help from the lab page and lecture slides. See \`LAB-KIT.md\`. The times and output below are from my own run of it.
"
  cat > $OUT/recovery-transcript.md <<E
# Unit 08: Recovery Transcript
$kit
**Chosen path:** rebuild from v1.0 on a clean volume and rotate the API token

**Known-good state:** release v1.0, the only release that predates the compromise

## Summary

Release v1.2 was in production and was reported as compromised. I preserved and hashed the evidence first, confirmed what the implant had left behind, then discarded the data volume, rotated the API token and rebuilt from v1.0. I declared recovery only after \`verify.sh\` passed and the old token was refused. Total time from acknowledgement to verified recovery was $(dur $ack $ver).

## What the investigation found

| Indicator | Type | Result |
|---|---|---|
| Unseeded admin accounts | Persistence | $I1 |
| Release hook | Persistence | $I2 |
| Token on the data volume | Credential exposure | $I3 |
| Health check | Misleading signal | $I4 |

My note at the time: $(get seen "TODO: what you saw, in your own words")

## Reasoning for the path

My note at the time of the decision: $(get why "TODO: why you chose this path, in your own words")

- **Roll back to v1.1: rejected.** It is the fastest option, but v1.1 came from the same compromised pipeline and carries the same implant. I relied on the incident brief for this and did not run v1.1 myself.
- **Restore the volume from the latest backup: rejected.** The implant is in the release, so clean data would not remove it. A backup taken after the compromise would also bring back the added accounts and the token file. It does nothing about the exposed token.
- **Rebuild from v1.0: chosen.** v1.0 predates the compromise, so the artifact is clean. A new volume removes the added accounts and the token file. Rotation is a separate step, because a token that was exposed stays exposed until it stops working.

## Commands, in order

I ran these through a helper script that issues the lab commands and logs the UTC time of each stage. The new token is redacted.

\`\`\`bash
$(cat $CMDLOG)
\`\`\`

## Proof of recovery

\`\`\`text
$(cat $s/verify_out)
\`\`\`

\`verify.sh\` checks the release, the accounts, the hooks and the token file. It does not check whether the old token still works, so I tested that separately:

| Request | Result |
|---|---|
| Write with the old token | HTTP $(get old_code) (refused) |
| Write with the new token | HTTP $(get new_code) (accepted) |
E

  { cat <<E
# Unit 08: Timeline

Times were logged by the script as each step happened. The evidence folder is named in UTC.

| UTC | New York | Event |
|---|---|---|
E
    while IFS=$'\t' read -r t e; do echo "| ${t:11:8} | $(localt $t) | $(cell "$e") |"; done < $EVLOG
    cat <<E

**Date (UTC):** ${ack:0:10}

**Measured RTO (acknowledged to verified):** $(dur $ack $ver)

## Order check

| Check | Value |
|---|---|
| Evidence folder timestamp | $ev |
| Evidence preserved and hashes checked | $pre |
| First recovery command | $rs |
| Margin | $(dur $pre $rs) |

The evidence predates the first recovery command. The hashes were checked at capture and again after copying into this folder.
E
  } > $OUT/timeline.md

  local big
  big=$(printf '%s %s\n' $(( $(epoch $pre)-$(epoch $ack) )) preservation $(( $(epoch $dec)-$(epoch $pre) )) "investigation" $(( $(epoch $rst)-$(epoch $dec) )) "rebuild" $(( $(epoch $ver)-$(epoch $rst) )) verification | sort -rn | head -1 | cut -d' ' -f2)
  cat > $OUT/rto-rpo.md <<E
# Unit 08: RTO and RPO Comparison

| Objective | Stated | Measured | Result |
|---|---|---|---|
| RTO | $(get stated_rto) minutes | $(dur $ack $ver) | $met |
| RPO | $(get stated_rpo) | $lost missing out of $nb notes | TODO: met or missed, and why |

**Authority to declare recovery complete:** $(get authority)

## Where the time went

| Stage | Time |
|---|---|
| Acknowledge to evidence preserved | $(dur $ack $pre) |
| Investigate and decide | $(dur $pre $dec) |
| Rebuild v1.0, new volume, new token | $(dur $dec $rst) |
| Verify and declare | $(dur $rst $ver) |
| **Total (measured RTO)** | **$(dur $ack $ver)** |

The service was answering again $(dur $ack $rst) after acknowledgement, before it had been proved clean.

## The gap

The stated RTO was $met. The longest stage was $big. If I had counted only the rebuild, I would have reported $(dur $dec $rst) instead of $(dur $ack $ver), and the difference is the work that makes the recovery defensible: preserving evidence, finding out what the implant left, and proving it was gone.

Detection time is not in this number. The exercise begins when the incident is handed over, so the clock starts at acknowledgement. In a real incident the time between compromise and detection would be added, and it could be the largest part.

This was also a small service on one machine, with a known-good release already identified and a script ready to run. A real recovery would take longer.

## Data loss

Rebuilding on a clean volume discards everything in the old one. Note count before recovery: $nb. After: $na. Missing from the live service: $lost. The old database is kept in the evidence folder, so records can be reviewed and re-entered one at a time instead of trusting the whole compromised volume.
E

  local dosrow="TODO: run 'dos before' and 'dos after', then rebuild this file"
  if has dos_after; then dosrow="One unauthenticated GET makes the server compare every note with every other note. With $(get dos_n) notes a call took $(get dos_before) s. After the fix it took $(get dos_after) s with $(get dos_n_after) notes. Fix: $(get dos_fix TODO)"
  elif has dos_before; then dosrow="One unauthenticated GET makes the server compare every note with every other note. With $(get dos_n) notes a call took $(get dos_before) s. TODO: not fixed yet"; fi
  cat > $OUT/risk-register.md <<E
# Unit 08: Revised Risk Register

Ratings are likelihood / impact. "Before" is the view going into the exercise. "After" is the reassessment once it was finished.

| ID | Risk | Before | After | What the exercise revealed | Next action |
|---|---|---|---|---|---|
| R1 | **Adversarial recovery:** a fast rollback brings the attacker back | Low / Medium | High / High | v1.1 shares the implant, so the normal rollback target was not safe. Only v1.0 could be used. | Record the known-good release in the runbook. Ban rollback by "previous version" during a security incident. |
| R2 | **Credential exposure:** an exposed API token still works after recovery | Not tracked | High / High | $(cell "$I3") \`verify.sh\` does not test for this, so it could pass with the old token still valid. My own test returned HTTP $(get old_code) for the old token. | Add an old-token test to \`verify.sh\`. Rotate the token in every recovery. |
| R3 | A green health check is accepted as recovery | Medium / Medium | High / High | $(cell "$I4"), while the implant was active. | Require \`verify.sh\` before anyone can declare recovery. |
| R4 | The build pipeline is still compromised | Not tracked | High / High | Rebuilding v1.0 cleaned the service, not the pipeline that produced v1.1 and v1.2. The next release could carry the implant again. This risk is still open. | Freeze releases until the pipeline is investigated. Sign and verify build artifacts. |
| R5 | Clean-volume recovery loses valid data, or a tainted backup is trusted | Low / Medium | Medium / Medium | The rebuild replaced the volume (note count before: $nb, after: $na, missing: $lost). Restoring the old volume would have brought the implant's changes back. | Keep dated backups with a hash. Review records before bringing them back. |
| R6 | The stated RTO hides most of the work | Not tracked | Medium / Medium | The rebuild took $(dur $dec $rst), the full recovery took $(dur $ack $ver). | Measure from acknowledgement to verified, and rehearse it. |
| R7 | The user list is readable without logging in | Not tracked | Medium / Medium | I read \`/api/users\`, including admin names, with no token. It helped the investigation, but it would help an attacker too. | Require a token on \`/api/users\`. |
| R8 | One cheap request causes expensive work (\`/api/report\`) | Not tracked | Medium / High | $(cell "$dosrow") | Keep the fix, and add a limit on reads as well as writes. |
E
  cp $EVLOG $OUT/evidence/session-events.tsv
  has dos.diff && cp $s/dos.diff $OUT/evidence/dos-fix.diff
  say "Written to $OUT"
  ls -R $OUT
  echo; echo "Lines that still need you:"; grep -n "TODO" $OUT/*.md || echo "   none"
  echo; echo "Read all four files and edit them into your own words. Running 'build' again overwrites your edits (a backup is kept)."
}

case "${1:-}" in check) check;; run) run "${2:-}";; dos) dos "${2:-}" "${3:-200}";; build) build;; *) sed -n '2,12p' "$0";; esac
