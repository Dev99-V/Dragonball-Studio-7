#!/usr/bin/env bash
# ==============================================================================
# DR7-Studio — Unified Agent Governance, Parity Check & CI/CD Test Loop (loop.sh)
# Compatible with Antigravity CLI (agy) & OpenAI Codex CLI (codex)
# ==============================================================================
set -euo pipefail

export PATH="$HOME/.cargo/bin:$PATH"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

CMD="${1:-status}"

case "$CMD" in
  --agy-session-start)
    # Consume stdin safely per AGY hooks.json SessionStart contract and emit valid JSON
    cat >/dev/null || true
    python3 - "$ROOT_DIR" << 'PY'
import json, pathlib, re, sys

root = pathlib.Path(sys.argv[1])
state_file = root / "state.json"
skills_file = root / "skills.md"
lerning_file = root / "lerning.md"

focus_summary = "Unknown"
active_task = "N/A"
open_cnt = 0
ver = "0.0.0"
if state_file.exists():
    st = json.loads(state_file.read_text(encoding="utf-8"))
    ver = st.get("project", {}).get("version", ver)
    cf = st.get("current_focus", {})
    active_task = cf.get("active_task_id", "N/A")
    focus_summary = cf.get("summary", "")
    open_cnt = len(st.get("open_issues", []))

def count_entries(md_path: pathlib.Path, start_tag: str, end_tag: str) -> int:
    if not md_path.exists():
        return 0
    txt = md_path.read_text(encoding="utf-8")
    m = re.search(re.escape(start_tag) + r"(.*?)" + re.escape(end_tag), txt, re.S)
    if not m:
        return 0
    return len(re.findall(r"^###\s+\[", m.group(1), re.M))

sk_cnt = count_entries(skills_file, "<!-- SKILLS_ENTRIES_START -->", "<!-- SKILLS_ENTRIES_END -->")
lr_cnt = count_entries(lerning_file, "<!-- LERNING_ENTRIES_START -->", "<!-- LERNING_ENTRIES_END -->")

msg = (
    f"[DR7-Studio v{ver} Bootstrap] "
    f"BẮT BUỘC tuân thủ 'AGENTS.md' (Hiến pháp), 'pipelines.md' (Quy trình tác nghiệp) & 'state.json' (Task hiện tại: {active_task} | Open issues: {open_cnt}). "
    f"Trạng thái: {focus_summary} "
    f"| Quy tắc phân biệt & đọc file: "
    f"(1) Mở đúng mục trong 'pipelines.md' ([PIPE-ASSET]/[PIPE-ITEM]/[PIPE-MAP]/[PIPE-TEST]/[PIPE-CLEANUP]/[MODULE-MAP]) trước khi làm; "
    f"(2) 'skills.md' ({sk_cnt} quy trình đã được Owner duyệt) KHÁC với '.agents/skills/*' (công cụ cấp thấp); "
    f"(3) Đọc 'lerning.md' ({lr_cnt} bài học lỗi đã fix) trước khi xử lý sprite/code; "
    f"(4) Cập nhật 'state.json' sau mỗi task và chạy './loop.sh test'."
)
print(json.dumps({"injectSteps": [{"systemMessage": {"systemMessage": msg}}]}, ensure_ascii=False))
PY
    ;;

  status)
    python3 - "$ROOT_DIR" << 'PY'
import json, pathlib, re, sys

root = pathlib.Path(sys.argv[1])
st = json.loads((root / "state.json").read_text(encoding="utf-8"))

def count_entries(md_path: pathlib.Path, start_tag: str, end_tag: str) -> int:
    txt = md_path.read_text(encoding="utf-8")
    m = re.search(re.escape(start_tag) + r"(.*?)" + re.escape(end_tag), txt, re.S)
    return len(re.findall(r"^###\s+\[", m.group(1), re.M)) if m else 0

sk_cnt = count_entries(root / "skills.md", "<!-- SKILLS_ENTRIES_START -->", "<!-- SKILLS_ENTRIES_END -->")
lr_cnt = count_entries(root / "lerning.md", "<!-- LERNING_ENTRIES_START -->", "<!-- LERNING_ENTRIES_END -->")

proj = st["project"]
cf = st["current_focus"]
print("======================================================================")
print(f" DR7-STUDIO STATUS — v{proj['version']} ({st['updated_at']})")
print("======================================================================")
print(f"• Mục tiêu dự án : {proj['name']} | Mobile: {', '.join(proj['target_platforms'])}")
print(f"• Hiệu năng      : {proj.get('performance_target', '60 FPS @ >2,000 real-time combat users')}")
print(f"• Backend        : {proj['backend']}")
ee = proj['engine_evaluation']
ee_parts = ee.get('candidates') or [x for x in (ee.get('phase_1'), ee.get('phase_2')) if x]
print(f"• Engine         : [{ee['status']}] {' | '.join(ee_parts)}")
print(f"• Task hiện tại  : {cf['active_task_id']} [{cf['status']}]")
print(f"  -> {cf['summary']}")
print(f"• Open Issues    : {len(st.get('open_issues', []))} vấn đề đang mở trong state.json")
print("----------------------------------------------------------------------")
print(" QUY TẮC BẮT BUỘC KHI NÀO ĐỌC / GHI CÁC FILE BỘ NHỚ:")
print("  1. [BẮT BUỘC MỌI PHIÊN] AGENTS.md (Hiến pháp gọn <=24KB), pipelines.md (Quy trình chi tiết) & state.json")
print(f"  2. [QUY TRÌNH ATLAS -> HOẠT ẢNH] skills.md (Hiện có: {sk_cnt} quy trình Owner đã duyệt):")
print("     -> KHÔNG nhầm với '.agents/skills/*' (skill công cụ tách nền/đóng gói sprite cấp thấp).")
print("     -> Chỉ GHI vào skills.md sau khi Owner nghiệm thu Human Test thành công.")
print(f"  3. [BÀI HỌC SỬA LỖI KỸ THUẬT] lerning.md (Hiện có: {lr_cnt} bài học lỗi):")
print("     -> Đọc trước khi code / sửa sprite; GHI ngay sau khi fix xong lỗi mới có kiểm chứng.")
print("======================================================================")
PY
    ;;

  check)
    echo "[loop.sh] Đang kiểm tra Hiến pháp AGENTS.md, đồng bộ Engine ⇄ Localhost 1:1 và bộ nhớ dự án..."
    python3 - "$ROOT_DIR" << 'PY'
import json, pathlib, re, subprocess, sys

root = pathlib.Path(sys.argv[1])
errors = []

# 1. Single canonical AGENTS.md (ensure redundant agent.md is removed!)
if (root / "agent.md").exists() or (root / "agent.md").is_symlink():
    errors.append("Phát hiện file dư thừa 'agent.md' — chỉ giữ duy nhất 'AGENTS.md' cho cả AGY CLI và OpenAI Codex.")

# 1b. Enforce 8A cleanup invariants: no godot-sprite3d/, aseprite/, or legacy tests/SkillAnimator2D.gd proxy
if (root / "tests" / "SkillAnimator2D.gd").exists():
    errors.append("Phát hiện proxy cũ tests/SkillAnimator2D.gd — mọi prefab phải trỏ thẳng res://scenes/SkillAnimator2D.gd.")
for bad_sub in ("godot-sprite3d", "aseprite"):
    found_bad = sorted(p for p in (root / "assets").glob(f"*/godot_bundle/{bad_sub}") if p.exists())
    if found_bad:
        errors.append(f"Phát hiện thư mục dư thừa '{bad_sub}' trong bundle (vi phạm Điều 3.3 / 8A): {[str(p.relative_to(root)) for p in found_bad]}")

required_files = [
    "VERSION",
    "AGENTS.md",
    "pipelines.md",
    "state.json",
    "skills.md",
    "lerning.md",
    "loop.sh",
    "assets/roster.json",
    ".agents/.gdignore",
    ".agents/hooks.json",
    ".agents/skills/dr7-governance/SKILL.md",
    ".agents/skills/dr7-governance/agents/openai.yaml",
]
for rel in required_files:
    if not (root / rel).exists():
        errors.append(f"Thiếu file bắt buộc: {rel}")

if (root / "pipelines.md").is_file():
    ptxt = (root / "pipelines.md").read_text(encoding="utf-8")
    for ptag in ("[PIPE-ASSET]", "[PIPE-ITEM]", "[PIPE-MAP]", "[PIPE-TEST]", "[PIPE-CLEANUP]", "[PIPE-PRE-BETA]", "[MODULE-MAP]"):
        if ptag not in ptxt:
            errors.append(f"pipelines.md thiếu mục bắt buộc: {ptag}")

dot_agent = root / ".agent"
if not dot_agent.exists() or dot_agent.resolve() != (root / ".agents").resolve():
    errors.append("Thư mục tương thích .agent chưa liên kết (symlink) chuẩn sang .agents")

# 2. Rule size limits (AGY <= 24,000 bytes, Codex <= 32,768 bytes)
if (root / "AGENTS.md").is_file():
    sz = (root / "AGENTS.md").stat().st_size
    if sz > 24000:
        errors.append(f"AGENTS.md vượt giới hạn 24,000 bytes của AGY CLI ({sz} bytes)")
    if sz < 500:
        errors.append("AGENTS.md quá ngắn, thiếu các điều khoản Hiến pháp bắt buộc")

# 3. VERSION sync across VERSION, state.json, project.godot & Rust Cargo.toml
ver_txt = (root / "VERSION").read_text(encoding="utf-8").strip() if (root / "VERSION").exists() else ""
if not re.match(r"^\d+\.\d+\.\d+$", ver_txt):
    errors.append(f"VERSION '{ver_txt}' không đúng chuẩn SemVer MAJOR.MINOR.PATCH")

if (root / "state.json").exists():
    try:
        st = json.loads((root / "state.json").read_text(encoding="utf-8"))
        for k in ("schema", "updated_at", "project", "mandatory_files", "current_focus", "open_issues", "task_history"):
            if k not in st:
                errors.append(f"state.json thiếu trường bắt buộc: {k}")
        if st.get("project", {}).get("version") != ver_txt:
            errors.append(f"Lệch version giữa VERSION ({ver_txt}) và state.json ({st.get('project', {}).get('version')})")
    except Exception as exc:
        errors.append(f"state.json lỗi cú pháp JSON: {exc}")

if (root / "project.godot").exists():
    pg = (root / "project.godot").read_text(encoding="utf-8")
    if f'config/version="{ver_txt}"' not in pg:
        errors.append(f"project.godot chưa đồng bộ config/version=\"{ver_txt}\"")

rust_cargo = root / "engines" / "rust_combat_sim" / "Cargo.toml"
if rust_cargo.exists():
    ct = rust_cargo.read_text(encoding="utf-8")
    if f'version = "{ver_txt}"' not in ct:
        errors.append(f"engines/rust_combat_sim/Cargo.toml chưa đồng bộ version = \"{ver_txt}\"")

export_presets = root / "export_presets.cfg"
if export_presets.exists():
    ep = export_presets.read_text(encoding="utf-8")
    if f'version/name="{ver_txt}"' not in ep:
        errors.append(f"export_presets.cfg (Android) chưa đồng bộ version/name=\"{ver_txt}\"")
    if f'application/short_version="{ver_txt}"' not in ep:
        errors.append(f"export_presets.cfg (iOS) chưa đồng bộ application/short_version=\"{ver_txt}\"")
    if 'name="Windows Desktop"' in ep and f'application/product_version="{ver_txt}"' not in ep:
        errors.append(f"export_presets.cfg (Windows) chưa đồng bộ application/product_version=\"{ver_txt}\"")

# 4. skills.md & lerning.md structural markers
for fname, s_tag, e_tag in [
    ("skills.md", "<!-- SKILLS_ENTRIES_START -->", "<!-- SKILLS_ENTRIES_END -->"),
    ("lerning.md", "<!-- LERNING_ENTRIES_START -->", "<!-- LERNING_ENTRIES_END -->"),
]:
    if (root / fname).exists():
        txt = (root / fname).read_text(encoding="utf-8")
        if s_tag not in txt or e_tag not in txt:
            errors.append(f"{fname} thiếu cặp thẻ đánh dấu {s_tag} ... {e_tag}")
        elif fname == "lerning.md":
            m_lr = re.search(rf"{re.escape(s_tag)}(.*?){re.escape(e_tag)}", txt, re.S)
            if m_lr:
                inside_ids = re.findall(r"^###\s+\[(LRN-\d+)\]", m_lr.group(1), re.M)
                all_ids = re.findall(r"^###\s+\[(LRN-\d+)\]", txt, re.M)
                if len(inside_ids) != len(all_ids):
                    errors.append(
                        f"lerning.md có {len(all_ids) - len(inside_ids)} bài học nằm ngoài thẻ {e_tag}"
                    )
                if len(all_ids) != len(set(all_ids)):
                    seen = set()
                    dups = sorted({x for x in all_ids if x in seen or seen.add(x)})
                    errors.append(f"lerning.md bị trùng mã bài học: {dups}")

# 5. Validate assets/roster.json schema consistency (no type drift, no duplicate archive paths)
if (root / "assets" / "roster.json").is_file():
    try:
        rj = json.loads((root / "assets" / "roster.json").read_text(encoding="utf-8"))
        for ch in rj.get("characters", []):
            cid = str(ch.get("character_id", "<unknown>"))
            if ch.get("status") != "finalized_owner_approved":
                errors.append(f"assets/roster.json [{cid}]: status phải là 'finalized_owner_approved', đang là {ch.get('status')!r}")
            if ch.get("atlas_stage") != "finalized_owner_approved":
                errors.append(f"assets/roster.json [{cid}]: atlas_stage phải là 'finalized_owner_approved', đang là {ch.get('atlas_stage')!r}")
            oa = ch.get("owner_animation_approval")
            if not isinstance(oa, dict):
                errors.append(f"assets/roster.json [{cid}]: owner_animation_approval phải là dict, đang là {type(oa).__name__}")
            else:
                for rk in ("status", "workflow_id", "approval_file", "atlas_sha256"):
                    if not oa.get(rk):
                        errors.append(f"assets/roster.json [{cid}]: owner_animation_approval thiếu trường '{rk}'")
                prev = oa.get("previous_approval_archive")
                if isinstance(prev, list) and len(prev) != len(set(prev)):
                    errors.append(f"assets/roster.json [{cid}]: previous_approval_archive bị trùng phần tử: {prev}")
    except Exception as exc:
        errors.append(f"assets/roster.json lỗi cú pháp JSON: {exc}")

# 6. Validate Engine ⇄ Localhost Zero-Drift Parity & Animation Completeness Gate
sys.path.insert(0, str(root / "tools" / "preview"))
import server as preview_server
parity = preview_server.verify_engine_localhost_parity()
if not parity["ok"]:
    for pe in parity["errors"]:
        errors.append(f"Lỗi đồng bộ Engine ⇄ Localhost: {pe}")
for w in parity.get("warnings", []):
    print(f"[WARN] {w}")
motion = preview_server.verify_motion_quality()
errors.extend(motion["errors"])
for cid, record in motion["characters"].items():
    if not record["release_approved"]:
        print(f"[WARN] {cid}: motion={record['status']}; Owner Human Test chưa nghiệm thu.")

# 6. Validate AGY SessionStart hook execution & JSON output contract
res = subprocess.run(
    [str(root / "loop.sh"), "--agy-session-start"],
    input="{}",
    text=True,
    capture_output=True,
    check=False,
)
if res.returncode != 0:
    errors.append(f"Hook --agy-session-start trả về mã lỗi {res.returncode}: {res.stderr}")
else:
    try:
        hk = json.loads(res.stdout)
        msg = hk["injectSteps"][0]["systemMessage"]["systemMessage"]
        if not isinstance(msg, str) or len(msg) < 20:
            errors.append("Output của --agy-session-start không đúng chuẩn injectSteps.systemMessage")
    except Exception as exc:
        errors.append(f"Output JSON của --agy-session-start không hợp lệ: {exc}")

if errors:
    for e in errors:
        print(f"[FAIL] {e}", file=sys.stderr)
    sys.exit(1)

print(f"[OK] Kiểm tra kỹ thuật / Hiến pháp / Engine ⇄ Localhost ({parity['checked_bundles']} gói SHA-256), VERSION v{ver_txt}. Nghiệm thu Owner theo motion_quality riêng.")
PY
    ;;

  log-task)
    if [ "$#" -lt 4 ]; then
      echo "Cách dùng: ./loop.sh log-task <TASK_ID> <status> <summary>" >&2
      exit 1
    fi
    TASK_ID="$2"
    TASK_STATUS="$3"
    shift 3
    TASK_SUMMARY="$*"
    python3 - "$ROOT_DIR" "$TASK_ID" "$TASK_STATUS" "$TASK_SUMMARY" << 'PY'
import datetime, json, pathlib, sys

root = pathlib.Path(sys.argv[1])
tid, tstatus, tsum = sys.argv[2], sys.argv[3], sys.argv[4]
st_path = root / "state.json"
st = json.loads(st_path.read_text(encoding="utf-8"))
now_iso = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

st["updated_at"] = now_iso
st["last_updated_utc"] = now_iso
st["current_focus"]["active_task_id"] = tid
st["current_focus"]["status"] = tstatus
st["current_focus"]["summary"] = tsum

updated = False
for item in st.get("task_history", []):
    if item.get("id") == tid:
        item["timestamp"] = now_iso
        item["status"] = tstatus
        item["summary"] = tsum
        updated = True
        break
if not updated:
    st.setdefault("task_history", []).append({
        "id": tid,
        "timestamp": now_iso,
        "status": tstatus,
        "summary": tsum,
    })

st_path.write_text(json.dumps(st, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"[OK] Đã ghi nhận {tid} [{tstatus}] vào state.json lúc {now_iso}")
PY
    ;;

  web-export)
    mkdir -p "$ROOT_DIR/build/web"
    touch "$ROOT_DIR/build/.gdignore"
    if [ ! -x "$ROOT_DIR/tools/godot/godot" ] || [ ! -f "$HOME/.local/share/godot/export_templates/4.7.2.stable/web_nothreads_release.zip" ]; then
      echo "[loop.sh] Đang tự động tải Godot 4.7.2 + Export Templates cho Godot Web..."
      bash "$ROOT_DIR/tools/godot/install_godot.sh" --with-templates
    fi
    echo "[loop.sh] Importing & exporting Godot 4.7.2 Web (Compatibility)..."
    "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --editor --import >/dev/null
    "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --export-release "Web" "$ROOT_DIR/build/web/index.html"
    python3 - "$ROOT_DIR/build/web/index.html" <<'PY'
from pathlib import Path
import sys

shell = Path(sys.argv[1])
html = shell.read_text(encoding="utf-8")
needle = "#canvas {\n\tdisplay: block;\n}"
assert needle in html, "Godot Web canvas CSS marker missing"
html = html.replace(needle, "#canvas {\n\tdisplay: block;\n\timage-rendering: pixelated;\n}", 1)
# Disable stale PWA Service Worker caching on localhost/127.0.0.1 so F5 always loads the newest index.pck immediately!
sw_guard = """<script>
if ((location.hostname === 'localhost' || location.hostname === '127.0.0.1') && 'serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then(regs => regs.forEach(r => r.unregister())).catch(() => {});
  if (window.caches && caches.keys) { caches.keys().then(ks => ks.forEach(k => { if (k !== 'dr7-godot-hash-v1') caches.delete(k); })).catch(() => {}); }
}
</script>
</head>"""
if "navigator.serviceWorker.getRegistrations()" not in html and "</head>" in html:
    html = html.replace("</head>", sw_guard, 1)
shell.write_text(html, encoding="utf-8")
PY
    python3 - "$ROOT_DIR/build/web/index.wasm" <<'PY'
import gzip, os
from pathlib import Path
import sys
src = Path(sys.argv[1])
if src.is_file():
    dst = src.with_name(src.name + ".gz")
    tmp = dst.with_name(dst.name + ".tmp")
    with src.open("rb") as fin, gzip.open(tmp, "wb", compresslevel=5) as fout:
        while True:
            chunk = fin.read(1024 * 1024)
            if not chunk:
                break
            fout.write(chunk)
    os.replace(tmp, dst)
PY
    echo "[OK] Godot Web export sẵn sàng tại build/web/index.html"
    ;;

  apk-debug)
    mkdir -p "$ROOT_DIR/build/android"
    touch "$ROOT_DIR/build/.gdignore"
    if [ ! -x "$ROOT_DIR/tools/godot/godot" ] || [ ! -f "$HOME/.local/share/godot/export_templates/4.7.2.stable/android_debug.apk" ]; then
      echo "[loop.sh] Đang tự động tải Godot 4.7.2 + Export Templates cho Android APK..."
      bash "$ROOT_DIR/tools/godot/install_godot.sh" --with-templates
    fi
    echo "[loop.sh] Importing & exporting Godot 4.7.2 Android Debug APK..."
    "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --editor --import >/dev/null
    "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --export-debug "Android" "$ROOT_DIR/build/android/dr7-studio-debug.apk"
    echo "[OK] Android APK xuất xong tại build/android/dr7-studio-debug.apk"
    ;;

  ios-repack)
    shift || true
    BASE_IPA="${1:-$ROOT_DIR/build/ios/base/dr7-studio-base.ipa}"
    OUT_IPA="$ROOT_DIR/build/ios/dr7-studio-unsigned.ipa"
    APP_VER="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")"
    if [ ! -f "$BASE_IPA" ]; then
      echo "[WARN] Chưa có base iOS IPA tại: $BASE_IPA" >&2
      echo "       Hãy chạy 1 lần workflow GitHub Actions 'Build iOS IPA' (signing_mode=unsigned_sideload)," >&2
      echo "       tải file .ipa nền đặt vào build/ios/base/dr7-studio-base.ipa rồi chạy lại './loop.sh ios-repack' hoặc './loop.sh build-all'." >&2
      exit 2
    fi
    bash "$ROOT_DIR/tools/ios/repack_ios_pck.sh" "$BASE_IPA" "$OUT_IPA"
    BASE_HOST="${DR7_ALTSTORE_BASE_URL:-http://localhost:8080}"
    python3 "$ROOT_DIR/tools/ios/generate_altstore_source.py" \
      --version "$APP_VER" \
      --ipa "$OUT_IPA" \
      --download-url "${BASE_HOST}/api/download-ios-unsigned.ipa" \
      --source-url "${BASE_HOST}/api/ios-altstore-source.json" \
      --icon-url "${BASE_HOST}/assets/app_icon/icon_512.png" \
      --output "$ROOT_DIR/build/ios/altstore-source.json"
    echo "[OK] iOS IPA đồng bộ sẵn sàng tại $OUT_IPA"
    ;;

  win-setup)
    bash "$ROOT_DIR/tools/windows/build_windows_setup.sh"
    ;;

  build-all)
    echo "[loop.sh] === Đồng bộ 1:1 Web + Android APK + iOS IPA + Windows setup.exe ==="
    "$ROOT_DIR/loop.sh" web-export
    "$ROOT_DIR/loop.sh" apk-debug
    if [ -f "$ROOT_DIR/build/ios/base/dr7-studio-base.ipa" ]; then
      "$ROOT_DIR/loop.sh" ios-repack "$ROOT_DIR/build/ios/base/dr7-studio-base.ipa"
    else
      echo "[INFO] Bỏ qua repack iOS IPA tự động vì chưa có build/ios/base/dr7-studio-base.ipa (cần tải 1 lần từ GitHub Actions macos-latest)."
    fi
    if command -v makensis >/dev/null 2>&1; then
      "$ROOT_DIR/loop.sh" win-setup
    else
      echo "[INFO] Bỏ qua build Windows setup.exe vì chưa cài 'makensis' (sudo apt-get install -y nsis)."
    fi
    echo "[loop.sh] === Tóm tắt SHA-256 đồng bộ bản build ==="
    sha256sum "$ROOT_DIR/build/web/index.pck" "$ROOT_DIR/build/android/dr7-studio-debug.apk"
    if [ -f "$ROOT_DIR/build/ios/dr7-studio-unsigned.ipa" ]; then
      sha256sum "$ROOT_DIR/build/ios/dr7-studio-unsigned.ipa"
    fi
    if [ -f "$ROOT_DIR/build/windows/dr7-studio-setup.exe" ]; then
      sha256sum "$ROOT_DIR/build/windows/dr7-studio-setup.exe"
    fi
    ;;

  deploy-staging)
    shift || true
    exec python3 "$ROOT_DIR/tools/alpha/deploy_alpha_r2_and_worker.py" "$@"
    ;;

  serve)
    shift
    exec python3 "$ROOT_DIR/tools/preview/server.py" "$@"
    ;;

  test)
    RAN_SUITES=("Governance" "Python")
    SKIPPED_SUITES=()
    "$ROOT_DIR/loop.sh" check
    echo "[loop.sh] Đang chạy Python Unit Tests..."
    python3 -m unittest discover -s "$ROOT_DIR/tests" -p "test_*.py" -v
    if [ -x "$ROOT_DIR/tools/godot/godot" ] && [ -f "$ROOT_DIR/project.godot" ]; then
      if [ ! -d "$ROOT_DIR/.godot/imported" ] || [ -z "$(ls -A "$ROOT_DIR/.godot/imported" 2>/dev/null)" ]; then
        echo "[loop.sh] Phát hiện chưa có cache .godot/imported — tự động chạy Godot --editor --import..."
        "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --editor --import >/dev/null
      fi
      echo "[loop.sh] Đang chạy Godot 4.7.2 Headless Engine Verification..."
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_character_bundles.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_tasmanian_charge.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_sarcosuchus_charge.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_dilophosaurus_power.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_bat_sonic.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_bat_turn.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_trex_turn.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_chilopoda_actions.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_arena_sandbox.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_alpha_login_and_sync.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_headless_two_clients.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_floating_camera_actions.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_shenron_summon.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_dragon_ball_items.gd
      "$ROOT_DIR/tools/godot/godot" --headless --path "$ROOT_DIR" --script res://tests/test_antamina_genki_cell_arena.gd
      RAN_SUITES+=("Godot 4")
      if command -v xvfb-run >/dev/null 2>&1; then
        echo "[loop.sh] Đang chạy Godot Compatibility Shader GPU Tests (opengl3)..."
        xvfb-run -a "$ROOT_DIR/tools/godot/godot" --rendering-driver opengl3 --path "$ROOT_DIR" --script res://tests/test_compatibility_shaders.gd
        xvfb-run -a "$ROOT_DIR/tools/godot/godot" --rendering-driver opengl3 --path "$ROOT_DIR" --script res://tests/test_shenron_dissolve_render.gd
        RAN_SUITES+=("Shaders")
      else
        echo "[SKIP] Bỏ qua Godot OpenGL3 Shader GPU Tests vì môi trường chưa cài 'xvfb-run'." >&2
        SKIPPED_SUITES+=("Shaders(no-xvfb-run)")
      fi
    else
      echo "[SKIP] Bỏ qua Godot 4 Headless Engine Verification vì chưa có binary tools/godot/godot." >&2
      SKIPPED_SUITES+=("Godot4(no-binary)" "Shaders(no-godot)")
    fi
    if [ -f "$ROOT_DIR/engines/rust_combat_sim/Cargo.toml" ] && command -v cargo >/dev/null 2>&1; then
      RUSTC_VER="$(rustc --version 2>/dev/null || echo 'Rust')"
      echo "[loop.sh] Đang chạy ${RUSTC_VER} Real-Time >2,000 Combat Engine Unit Tests..."
      cargo test --manifest-path "$ROOT_DIR/engines/rust_combat_sim/Cargo.toml"
      RAN_SUITES+=("Rust")
    else
      echo "[SKIP] Bỏ qua Rust cargo test vì môi trường chưa cài 'cargo'." >&2
      SKIPPED_SUITES+=("Rust(no-cargo)")
    fi
    RAN_SUMMARY="$(printf '%s + ' "${RAN_SUITES[@]}")"
    RAN_SUMMARY="${RAN_SUMMARY% + }"
    if [ "${#SKIPPED_SUITES[@]}" -gt 0 ]; then
      SKIP_SUMMARY="$(printf '%s, ' "${SKIPPED_SUITES[@]}")"
      SKIP_SUMMARY="${SKIP_SUMMARY%, }"
      echo "[OK] Kiểm thử kỹ thuật './loop.sh test' ĐÃ CHẠY: (${RAN_SUMMARY}) exit 0 | BỎ QUA: [${SKIP_SUMMARY}]. Nghiệm thu chuyển động theo motion_quality và Owner Human Test riêng."
    else
      echo "[OK] Kiểm thử kỹ thuật './loop.sh test' (${RAN_SUMMARY}) exit 0. Nghiệm thu chuyển động theo motion_quality và Owner Human Test riêng."
    fi
    ;;

  *)
    echo "Cách dùng: ./loop.sh {status|check|test|serve|web-export|apk-debug|ios-repack [base.ipa]|win-setup|build-all|deploy-staging [--sync-ios-base]|log-task <ID> <status> <summary>|--agy-session-start}" >&2
    exit 1
    ;;
esac
