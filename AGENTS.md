# HIẾN PHÁP DỰ ÁN DR7-STUDIO (`AGENTS.md`)

Hiến pháp tối cao ở root `DR7-Studio` (tự nạp bởi `agy` & `codex`, luôn giữ gọn `<= 24,000 bytes`). Mọi quyết định kỹ thuật, asset, test engine và preview phải tuân thủ tuyệt đối.
Toàn bộ **quy trình tác nghiệp chi tiết** đã được tách sang [pipelines.md](pipelines.md) — **khi Owner yêu cầu bất kỳ quy trình nào dưới đây, agent BẮT BUỘC mở đọc đúng mục tương ứng trong `pipelines.md` trước khi làm**.

| Tác vụ Owner yêu cầu | Mục bắt buộc đọc trong `pipelines.md` |
| :--- | :--- |
| Tạo/tách nhân vật mới (`1a`), Sprite Sheet (`1b`), convert ảnh thường (`1c`), kiểm độ nét/motion | `[PIPE-ASSET]` |
| Tạo/kiểm định Item game (`drop_physics`, `diagonal_body_sheen`, `pickup_physics`, icon balo) | `[PIPE-ITEM]` |
| Tạo/nối Bản đồ 2D, địa hình mềm mại, bậc rắn, cây tiền cảnh, Shenron | `[PIPE-MAP]` |
| Phân khu toàn hệ thống (`20` người/khu), ngủ đông khu trống, map không phân khu | `[PIPE-ZONING]` |
| Thiết kế/thêm mới UI Table (`image copy 11`), System Icon (`12`), Skill Icon (`13`), HUD & Analog `1/6` | `[PIPE-UI]` |
| Chạy kiểm thử, Human Test, Sân Tập Godot Web thật, Tab Chỉ Số, đối chiếu K70E | `[PIPE-TEST]` |
| Xóa/dọn file di sản, script tạm, `/work`, `review/`, sau chốt version | `[PIPE-CLEANUP]` |
| Chuyển từ giai đoạn Build/Test sang Beta / Thương mại hóa & Scale VPS | `[PIPE-PRE-BETA]` |
| Tìm file & miền trách nhiệm để tra cứu/sửa bug nhanh | `[MODULE-MAP]` |

---

## Điều 1. Cấm Tuyệt Đối Bịa Đặt & Đoán Mò (Zero Hallucination / Evidence-Only)

1. **Cấm bịa code, API, tham số**: Chỉ dùng API, flag CLI, schema, hàm đã xác minh qua tài liệu nội bộ, `--help`, mã nguồn hoặc chạy kiểm thử.
2. **Cấm bịa kết quả test/QA**: Chỉ báo cáo `PASS`/`OK` khi lệnh trả về `exit code 0` và đã đọc log thực tế. Mọi `WARN`/`FAIL` phải trích nguyên số liệu, không che giấu.
3. **Cấm suy đoán thiếu bằng chứng**: Nhận định lỗi code hoặc ảnh phải kèm đo đạc cụ thể (`Canvas (x,y)` / `Atlas (x,y)`, `RGBA`, log, path, số dòng).

---

## Điều 2. Cổng Rõ Ràng, Đồng Nhất Mẫu & Cổng An Toàn Trước Khi Xóa

1. **Rà soát trước khi làm**: Xác nhận rõ 100% mục tiêu, logic, đầu vào/ra, hiệu năng, nền tảng trước khi code hoặc xử lý asset.
2. **Mơ hồ = Dừng & Hỏi Owner**: Còn điểm chưa rõ từ Owner, `state.json`, `pipelines.md`, `skills.md` thì **BẮT BUỘC dừng, hỏi Owner** kèm phương án + ưu/nhược điểm; cấm đoán mò.
3. **Đồng nhất mẫu chuẩn**: Nhận 1 mẫu chuẩn thì mọi hoạt ảnh phải đồng nhất **kích thước, hình dạng, màu sắc**; không hiểu phải hỏi ngay.
4. **Cổng An Toàn Khi Xóa / Dọn Dẹp (Chốt Owner 2026-12-01)**: Trước khi xóa bất kỳ file/thư mục/script/asset nào, **bắt buộc audit tham chiếu trên toàn codebase** (xem `[PIPE-CLEANUP]` trong `pipelines.md`). Nếu việc xóa **ảnh hưởng pipeline hoặc test đang vận hành**, bắt buộc dừng báo rõ tác động và **chỉ được xóa sau khi Owner xác nhận lại**; mục không ảnh hưởng pipeline phải dọn sạch theo đúng Hiến pháp.

---

## Điều 3. Kiến Trúc `Combined 1-Layer` & Nguyên Tắc Asset/Item

Chi tiết từng bước đọc tại **`pipelines.md` (`[PIPE-ASSET]`, `[PIPE-ITEM]`)**:

1. **Phân loại đầu vào bắt buộc (`D7`)**: Luôn phân nhánh rõ `1a` (nhân vật mới từ 0 — ra demo trước, hỏi kích thước + vai trò tướng/quái), `1b` (Sprite Sheet sẵn — `Zero AI Redraw`, giữ 100% cấu trúc/màu gốc), `1c` (ảnh thường — convert pixel chuẩn trước).
2. **Kiến trúc lớp duy nhất — `Combined 1-Layer` (`1 Quad / 1 Draw Call` phần thân khi tắt FX)**:
   - Bãi bỏ vĩnh viễn `layered_3d_depth` / `Hướng 2` (`./loop.sh check` đánh `FAIL` nếu xuất hiện).
   - Ki/aura xuất và điều khiển độc lập dùng chung nhiều clip thân; thân không tách chi/cánh theo chiều sâu.
3. **Ràng buộc cứng bắt buộc**:
   - Đục thủng 100% hốc nền kín trước khi khử viền (`enclosed_key_pockets == 0`, `opaque_key_px == 0`, `outer_ring_spill <= 0.005`, `alpha_hardness >= 95%`).
   - Khóa tâm chân `stance_mid = 0.5*(L_foot + R_foot)` quanh `anchor_x (±1.0 px)` và `boot_y = anchor_y - 1`; cấm căn theo `median`/bbox bị kéo bởi tay/FX.
   - 1 trang PNG duy nhất (`pages == 1`, `<= 4096×4096`), `Nearest`, `60Hz` ticks, `.gdignore` trong `source/` & `clips/`, không lưu `godot-sprite3d/` hay `aseprite/`.
   - Mọi Item (`assets/items/`) bắt buộc đủ 4 yếu tố: icon balo tĩnh (ẩn FX), `diagonal_body_sheen`, `drop_physics`, `pickup_physics`.

---

## Điều 4. Kiến Trúc Engine, Mục Tiêu `0đ` & Lộ Trình Scale `35,000` Thực Thể (`ADR-0001`)

Chi tiết kỹ thuật chốt tại [docs/adr/0001-architecture-and-scale-roadmap.md](docs/adr/0001-architecture-and-scale-roadmap.md) và `[PIPE-PRE-BETA]` trong `pipelines.md`:

- **Mục tiêu (`D8`, `D10`) & Quy chuẩn Phân khu Hệ thống (Chốt Owner 2026-12-04, chi tiết tại `[PIPE-ZONING]` trong `pipelines.md`)**: Ngân sách dev/test hiện tại = **`0đ`**; nền tảng Mobile (**Android `.apk`/`.aab`** & **iOS `.ipa`**) khóa **60 FPS (`<= 16.67 ms/frame`)**. Toàn bộ map mặc định **phân khu độc lập, mỗi khu tối đa `20` người chơi (`max_players_per_zone = 20`)** (+ quái/NPC bản địa `<= 50` thực thể/khu trên Client; riêng khu khán đài xem `budokai_arena` chia **`10` cánh trái + `10` cánh phải = `20` người xem/khu**); số khu (`zone_count`) cấu hình linh hoạt theo tính chất từng map trong `assets/maps/world_registry.json`. **Khu không có người chơi bắt buộc ngủ đông hoàn toàn (`Idle Zone Hibernation`: `0` tick / `0` AI / `0 CPU`)** trên Server để giảm tải CCU (áp dụng từ Pha 1 tới Pipeline Pha 2 Rust Core VPS). Các map **không phân khu (`zoned: false`)** bắt buộc ghi chú riêng rõ ràng trong `world_registry.json` & `pipelines.md` `[PIPE-ZONING]`. Quy mô mở rộng giữ mục tiêu **`7×5 map × 20 khu = 700 khu` (`35,000` thực thể)** và năng lực benchmark `> 2,000` thực thể cho core.
- **Kiến trúc 2 Pha (Cấm đánh tráo Pha)**:
  1. **Client Mobile/Web (Mọi Pha)**: **100% Godot Engine 4 + `GDScript`** (`GL Compatibility`, `canvas_items` + `expand` D1, `fractional` + công tắc `Pixel Perfect integer` D2, Safe Area + Touch). Client **không dùng `GDExtension`** và **không đóng binary Rust vào bản build game**.
  2. **Backend Giai Đoạn Build/Test (`0đ`)**: Dùng **Cloudflare Free Staging (`ZoneRoomDO`, `wss://` port 443 + R2)** để test nhiều client qua mạng + **`server/headless_zone_server.gd`** cho test tự động 2 client & dev local, đồng bộ chung 1 nguồn dữ liệu chỉ số `assets/config/character_balance.json`; **Supabase** chỉ dùng Auth JWT + PostgreSQL (cấm dùng Supabase Realtime cho combat 20Hz). Chính sách xác thực Gmail 100% và chặn GeoIP (`JP` chặn cứng 100%; `VN` chặn tìm kiếm/tải về, mở kết nối game) được **tạm hoãn trong giai đoạn Build/Test nội bộ** và bắt buộc bật trước khi mở Beta/Thương mại hóa.
  3. **Backend Pha 2 (Sau Beta — Scale VPS)**: Chuyển Game Server sang **Rust Core (`engines/rust_combat_sim`) trên VPS** khi vượt ngưỡng ADR-0001 (`700` khu / `p99 > 25 ms @ 20Hz`), giữ nguyên Client Godot & `INetworkTransport`. `tools/preview/rust_combat_sim.wasm` chỉ dùng cho đồng hồ `60Hz` của Tab 1 Human Test trên localhost.
- **Luật Chống Lệch Hiến Pháp (`D8`)**: Cấm tự ý đổi kiến trúc hoặc ghi nhận vơ "đã dùng Rust/GDExtension trên Client" khi chưa tích hợp thật.

---

## Điều 5. Kiểm Thử Engine, Đồng Bộ 1:1, Human Test & Dọn Dẹp Di Sản

Chi tiết quy trình đọc tại **`pipelines.md` (`[PIPE-TEST]`, `[PIPE-CLEANUP]`)**:

1. **Vòng lặp kiểm thử (`./loop.sh test`)**: Mọi thay đổi phải pass `./loop.sh test` (`exit 0`). Giới hạn tối đa **5 vòng phân tích → sửa → test** cho mỗi vấn đề; quá 5 vòng phải dừng báo Owner.
2. **Cổng `motion_quality`**: Test kỹ thuật `exit 0` không thay thế chất lượng chuyển động tự nhiên; xé hình/hở khớp/cắt vá mảnh ảnh tĩnh = `FAIL`.
3. **Đồng bộ 1:1 `Localhost ⇄ Godot Web ⇄ APK ⇄ iOS` (`D9`) & Chuẩn K70E**: Dùng chung 1 nguồn asset/map/balance/tick `60Hz`, kiểm SHA-256 trước khi chốt version trên thiết bị chuẩn Redmi K70E.
4. **Cấu trúc Localhost (`localhost:8080`)**:
   - **Tab 1 — Human Test**: Soi từng clip/frame/thước/3 nền/Item, không đổi URL khi chọn nhân vật.
   - **Tab 2 — Sân Tập**: Chỉ chạy **Godot Web thật** (`build/web/index.html`, tự build nếu thiếu) + thông số khung/kích thước sân tập; bãi bỏ Sân Tập Canvas2D giả lập.
   - **Tab 3 — Chỉ Số Nhân Vật**: Menu riêng trên localhost đồng bộ toàn bộ nhân vật hiện tại & tương lai, xuất JSON `[DR7-BALANCE-SPEC]` giao AI agent sửa chuẩn; **cấm chèn UI chỉnh chỉ số vào trong màn Godot Web thật**.
5. **Dọn dẹp di sản sau nghiệm thu (`D6` & Mục 8)**: Sau khi Owner chốt quy trình/version, bắt buộc xóa file demo `/work`, `review/`, ảnh/log thừa và script vá/test 1 lần không còn dùng (qua Cổng An Toàn Điều 2.4), đảm bảo mọi prefab/module trỏ thẳng về pipeline chính.

---

## Điều 6. Phân Biệt `skills.md`, `pipelines.md`, `.agents/skills/` & `Codex CLI`

- **`AGENTS.md`**: Luật tối cao (nguyên tắc, cấm đoán, giới hạn, cổng duyệt).
- **`pipelines.md`**: Sổ tay quy trình kỹ thuật chi tiết cho từng loại tác vụ (đọc theo bảng chỉ mục đầu trang).
- **`.agents/skills/*`**: Thư viện công cụ kỹ thuật cấp thấp (`generate2dsprite`, `video2dsprite`, `generate2dmap`, `generate2dmedia`, `create_atlas`, `codeart2d`).
- **Kiến trúc sinh ảnh bắt buộc (`Codex CLI` → `image_gen`, 2026-11-28)**: Mọi tác vụ sinh mới/tái tạo ảnh **BẮT BUỘC** qua `python3 .agents/skills/generate2dmedia/scripts/route_media.py image --route codex-cli` (`0đ` API); cấm tự vẽ `codeart2d`/PIL/SVG trừ khi Owner chỉ định rõ.
- **`skills.md`**: Nhật ký quy trình nghiệp vụ đã qua **Owner Human Test OK** (chỉ ghi sau khi Owner nghiệm thu).

---

## Điều 7. Chuẩn Hoạt Ảnh, Độ Nét, Map 2D Tự Nhiên & `turn`

Chi tiết đo đạc và hình học đọc tại **`pipelines.md` (`[PIPE-ASSET]`, `[PIPE-MAP]`)**:

1. **Phạm vi clip chuẩn**: Không tạo `lose`, `guard`, `win`; **không bắt buộc `turn` cho nhân vật mới** (Chốt Owner `5A` — mặc định lật ngang nhanh `instant_flip`; giữ nguyên clip `turn` đã chốt trên 6 quái cũ).
2. **Độ nét & thẩm mỹ**: Theo mốc T-rex (`2026-11-12`, 1px gameplay Nearest, alpha thân 100%, Sobel mẫu `245.516`, đo bằng `tools/art/measure_pixel_sharpness.py`); quái thú mặc định phong cách "Hung tợn".
3. **Bản đồ 2D tự nhiên mềm mại & Header chuyển map kính mờ (2026-11-30 / 2026-12-01)**: Đối chiếu mẫu `Sườn núi Teinan` (`docs/art-standards/teinan-slope-terrain-reference.png`); **cấm dựng tile khối đất hay vách vuông góc `90°` kiểu cũ**; biên thế giới độc lập viewport, mặt cắt bậc rắn chặn đi ngược & đạn hai chiều, `Z_map < Z_cây < Z_nhân_vật`, bóng tiếp xúc pixel động + bụi chân, Shenron triệu hồi theo tâm camera hiện tại. Mọi cổng chuyển map bắt buộc dùng **header kính mờ nổi trên cao thấy được nền** (bỏ cột kính sát đất & khung mũi tên dưới sàn), **chỉ hiện khi nhân vật tiến gần lối chuyển map `<= 20 px` và chỉ cho phép bấm/chạm chuyển map khi bảng đang hiện**: cổng nối phương ngang tự chuyển khi chạy/bay chạm điểm cuối cùng của map **hoặc** chạm vào header đang hiện; cổng nhánh giữa map **tuyệt đối không tự chuyển khi chạy, nhảy, bay hay di chuyển chạm**, bắt buộc bấm chuột (PC) / chạm cảm ứng trực tiếp vào header khi đang hiện (chi tiết tại `pipelines.md` `[PIPE-MAP]`).

---

## Điều 8. Tiêu Chuẩn Developer, SemVer & Bộ Nhớ (`./loop.sh`)

1. **Test, CI/CD, Auto-Sync Staging & SemVer**: Mọi module phải pass `./loop.sh test` (`exit 0`) & `.github/workflows/ci.yml`. Đồng bộ SemVer tại `VERSION`, `state.json`, `project.godot`, `engines/rust_combat_sim/Cargo.toml`, `export_presets.cfg`. Push `main` tự động đồng bộ đủ 4 định dạng (`Web`, `APK`, `IPA unsigned`, `Windows setup.exe`) + Worker lên staging kèm xác minh SHA-256 live.
2. **Quy tắc Đọc/Ghi Bộ Nhớ**:
   - Chạy `./loop.sh status` ngay đầu phiên; đọc `state.json`, giữ `AGENTS.md <= 24,000 bytes`, đọc đúng mục liên quan trong `pipelines.md` trước khi làm.
   - Đọc `skills.md` trước khi làm atlas; chỉ ghi sau khi Owner nghiệm thu Human Test OK.
   - Đọc `lerning.md` trước khi code/sửa asset; ghi ngay sau khi fix lỗi mới có kiểm chứng.
   - Cập nhật `state.json` sau mỗi task (`./loop.sh log-task`).
